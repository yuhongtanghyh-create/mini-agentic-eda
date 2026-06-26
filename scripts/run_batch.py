"""Run a small batch of Claude-generated Verilog tasks and summarize results."""

from __future__ import annotations

import argparse
import csv
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_MODEL = os.environ.get("ANTHROPIC_MODEL", "claude-opus-4-8")
REPORT_RE = re.compile(r"^report:\s+(.+)$", re.MULTILINE)

DEFAULT_TASKS = [
    {
        "name": "batch_mux2",
        "spec": "Generate a purely combinational 2-to-1 mux with inputs a, b, sel and output y. y should equal b when sel is 1, otherwise a.",
        "max_repairs": 1,
        "inject_failure": "none",
    },
    {
        "name": "batch_parity4",
        "spec": "Generate a purely combinational parity module with input [3:0] x and output y. y should be the XOR parity of all four bits.",
        "max_repairs": 1,
        "inject_failure": "none",
    },
    {
        "name": "batch_repair_xnor",
        "spec": "Generate a purely combinational two-input XNOR gate module with inputs a and b and output y.",
        "max_repairs": 1,
        "inject_failure": "corrupt_module_name",
    },
]


def _utc_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def _batch_report_path(label: str) -> Path:
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    safe_label = re.sub(r"[^A-Za-z0-9_.-]+", "_", label).strip("_") or "batch"
    return PROJECT_ROOT / "results" / "batches" / f"{stamp}_{safe_label}.json"


def _csv_report_path(json_path: Path) -> Path:
    return json_path.with_suffix(".csv")


def _display_path(path: Path) -> str:
    try:
        return str(path.relative_to(PROJECT_ROOT))
    except ValueError:
        return str(path)


def _load_tasks(path: Path | None) -> list[dict[str, Any]]:
    if path is None:
        return DEFAULT_TASKS
    data = json.loads(path.read_text())
    if not isinstance(data, list):
        raise ValueError("task file must contain a JSON array")
    tasks: list[dict[str, Any]] = []
    for i, item in enumerate(data):
        if not isinstance(item, dict):
            raise ValueError(f"task #{i + 1} must be an object")
        name = item.get("name")
        spec = item.get("spec")
        if not isinstance(name, str) or not isinstance(spec, str):
            raise ValueError(f"task #{i + 1} must contain string fields name and spec")
        tasks.append({
            "name": name,
            "spec": spec,
            "max_repairs": int(item.get("max_repairs", 1)),
            "inject_failure": item.get("inject_failure", "none"),
        })
    return tasks


def _run_one(task: dict[str, Any], model: str, force: bool) -> dict[str, Any]:
    cmd = [
        sys.executable,
        str(PROJECT_ROOT / "scripts" / "agent_generate.py"),
        "--name", task["name"],
        "--spec", task["spec"],
        "--model", model,
        "--max-repairs", str(task["max_repairs"]),
        "--inject-failure", task["inject_failure"],
    ]
    if force:
        cmd.append("--force")

    proc = subprocess.run(cmd, cwd=PROJECT_ROOT, capture_output=True, text=True)
    match = REPORT_RE.search(proc.stdout)
    report_path = PROJECT_ROOT / match.group(1) if match else None
    run_report = None
    if report_path is not None and report_path.exists():
        run_report = json.loads(report_path.read_text())

    return {
        "task": task,
        "returncode": proc.returncode,
        "run_report": _display_path(report_path) if report_path else None,
        "stdout_tail": "\n".join(proc.stdout.splitlines()[-20:]),
        "stderr_tail": "\n".join(proc.stderr.splitlines()[-20:]),
        "summary": _summarize_run_report(run_report, proc.returncode),
    }


def _summarize_run_report(run_report: dict[str, Any] | None, returncode: int) -> dict[str, Any]:
    if run_report is None:
        return {
            "passed": False,
            "status": "missing_report",
            "attempts_used": None,
            "repair_used": None,
            "input_tokens": 0,
            "output_tokens": 0,
            "cache_creation_input_tokens": 0,
            "cache_read_input_tokens": 0,
            "cells": None,
            "wires": None,
            "returncode": returncode,
        }

    attempts = run_report.get("attempts", [])
    token_totals = {
        "input_tokens": 0,
        "output_tokens": 0,
        "cache_creation_input_tokens": 0,
        "cache_read_input_tokens": 0,
    }
    for attempt in attempts:
        usage = attempt.get("usage") or {}
        for key in token_totals:
            token_totals[key] += int(usage.get(key) or 0)

    final_attempt = attempts[-1] if attempts else {}
    final_synth = final_attempt.get("synthesis") or {}
    attempts_used = run_report.get("attempts_used") or len(attempts)
    passed = run_report.get("status") == "passed"
    return {
        "passed": passed,
        "status": run_report.get("status"),
        "attempts_used": attempts_used,
        "repair_used": attempts_used > 1,
        **token_totals,
        "cells": final_synth.get("cells") if passed else None,
        "wires": final_synth.get("wires") if passed else None,
        "returncode": returncode,
    }


def _aggregate(results: list[dict[str, Any]]) -> dict[str, Any]:
    total = len(results)
    passed = sum(1 for r in results if r["summary"]["passed"])
    repaired = sum(1 for r in results if r["summary"]["passed"] and r["summary"]["repair_used"])
    attempted_repairs = sum(1 for r in results if (r["summary"].get("attempts_used") or 0) > 1)
    token_keys = ["input_tokens", "output_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]
    token_totals = {key: sum(r["summary"][key] for r in results) for key in token_keys}
    cell_values = [r["summary"]["cells"] for r in results if r["summary"]["cells"] is not None]
    return {
        "total": total,
        "passed": passed,
        "failed": total - passed,
        "pass_rate": passed / total if total else None,
        "repaired": repaired,
        "attempted_repairs": attempted_repairs,
        "repair_rate_among_passed": repaired / passed if passed else None,
        **token_totals,
        "cells_total": sum(cell_values),
        "cells_avg_passed": sum(cell_values) / len(cell_values) if cell_values else None,
    }


def _write_json_report(path: Path, report: dict[str, Any]) -> None:
    path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")


def _write_csv_report(path: Path, report: dict[str, Any]) -> None:
    fields = [
        "name", "passed", "status", "attempts_used", "repair_used",
        "input_tokens", "output_tokens", "cache_creation_input_tokens", "cache_read_input_tokens",
        "cells", "wires", "run_report",
    ]
    with path.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fields)
        writer.writeheader()
        for result in report["results"]:
            summary = result["summary"]
            writer.writerow({
                "name": result["task"]["name"],
                "passed": summary["passed"],
                "status": summary["status"],
                "attempts_used": summary["attempts_used"],
                "repair_used": summary["repair_used"],
                "input_tokens": summary["input_tokens"],
                "output_tokens": summary["output_tokens"],
                "cache_creation_input_tokens": summary["cache_creation_input_tokens"],
                "cache_read_input_tokens": summary["cache_read_input_tokens"],
                "cells": summary["cells"],
                "wires": summary["wires"],
                "run_report": result["run_report"],
            })


def _save_batch_reports(json_path: Path, report: dict[str, Any]) -> Path:
    csv_path = _csv_report_path(json_path)
    _write_json_report(json_path, report)
    _write_csv_report(csv_path, report)
    return csv_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Run a small batch of mini-agentic-eda Claude generation tasks.")
    parser.add_argument("--tasks", type=Path, help="Optional JSON task list; defaults to a built-in 3-task smoke batch")
    parser.add_argument("--label", default="smoke", help="Label for the batch report filename")
    parser.add_argument("--model", default=DEFAULT_MODEL, help=f"Claude model to use (default: {DEFAULT_MODEL})")
    parser.add_argument("--force", action="store_true", help="Overwrite existing example directories")
    args = parser.parse_args()

    tasks = _load_tasks(args.tasks)
    report_path = _batch_report_path(args.label)
    csv_path = _csv_report_path(report_path)
    batch_report: dict[str, Any] = {
        "label": args.label,
        "model": args.model,
        "started_at": _utc_now(),
        "completed_at": None,
        "tasks": tasks,
        "results": [],
        "aggregate": None,
        "csv_report": _display_path(csv_path),
    }

    report_path.parent.mkdir(parents=True, exist_ok=True)
    _save_batch_reports(report_path, batch_report)

    for i, task in enumerate(tasks, start=1):
        print(f"[{i}/{len(tasks)}] {task['name']}")
        result = _run_one(task, args.model, args.force)
        batch_report["results"].append(result)
        batch_report["aggregate"] = _aggregate(batch_report["results"])
        _save_batch_reports(report_path, batch_report)
        print(json.dumps(result["summary"], ensure_ascii=False))

    batch_report["completed_at"] = _utc_now()
    batch_report["aggregate"] = _aggregate(batch_report["results"])
    _save_batch_reports(report_path, batch_report)

    print("aggregate:", json.dumps(batch_report["aggregate"], ensure_ascii=False))
    print(f"batch report: {_display_path(report_path)}")
    return 0 if batch_report["aggregate"]["failed"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())

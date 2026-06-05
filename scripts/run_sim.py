"""Run iverilog + vvp on an example directory.

Convention (see Day 3 design notes):
  examples/<name>/
    <name>.v          ← RTL (file without "tb_" prefix)
    tb_<name>.v       ← testbench, prints "TEST PASSED" / "TEST FAILED: ..."

Public entry point: run_sim(example_dir) -> dict
"""

from __future__ import annotations

import re
import shutil
import subprocess
from pathlib import Path


# ---------- internal helpers ----------

def _find_sources(example_dir: Path) -> tuple[Path, Path]:
    """Return (rtl_path, tb_path) by scanning *.v files."""
    v_files = sorted(example_dir.glob("*.v"))
    tb_files = [f for f in v_files if f.name.startswith("tb_")]
    rtl_files = [f for f in v_files if not f.name.startswith("tb_")]
    if len(tb_files) != 1 or len(rtl_files) != 1:
        raise FileNotFoundError(
            f"{example_dir}: expected exactly one RTL and one tb_ file, "
            f"got rtl={rtl_files} tb={tb_files}"
        )
    return rtl_files[0], tb_files[0]


_COMPILE_ERR = re.compile(r"^([\w./-]+\.v):(\d+):\s*(.*)$", re.MULTILINE)


def _summarize_compile_errors(stderr: str, max_lines: int = 5) -> str:
    """Pull a few file:line: msg lines out of iverilog stderr."""
    hits = _COMPILE_ERR.findall(stderr)
    if not hits:
        # fall back: first few non-empty lines
        lines = [ln for ln in stderr.splitlines() if ln.strip()]
        return "\n".join(lines[:max_lines]).strip()
    out = []
    for f, ln, msg in hits[:max_lines]:
        out.append(f"{Path(f).name}:{ln}: {msg.strip()}")
    return "\n".join(out)


def _summarize_runtime_fails(stdout: str, max_lines: int = 5) -> str:
    """Pull lines starting with FAIL or containing 'FAILED:' from vvp stdout."""
    fails = [ln for ln in stdout.splitlines()
             if ln.startswith("FAIL") or "FAILED:" in ln]
    return "\n".join(fails[:max_lines]).strip()


# ---------- public API ----------

def run_sim(example_dir: str | Path, timeout: int = 30) -> dict:
    """Compile + simulate one example directory.

    Returns a dict with these keys (always present):
        passed:           bool
        stage:            "compile" | "run"  (which stage decided pass/fail)
        compile_ok:       bool
        run_ok:           bool
        error_summary:    short, agent-friendly explanation when not passed
        stdout:           full vvp stdout (may be long)
        stderr:           full iverilog/vvp stderr
    """
    example_dir = Path(example_dir).resolve()
    rtl, tb = _find_sources(example_dir)
    sim_bin = example_dir / "sim"
    if sim_bin.exists():
        sim_bin.unlink()

    result: dict = {
        "passed": False,
        "stage": "compile",
        "compile_ok": False,
        "run_ok": False,
        "error_summary": "",
        "stdout": "",
        "stderr": "",
        "rtl": rtl.name,
        "tb": tb.name,
    }

    # ---- 1) compile with iverilog ----
    compile = subprocess.run(
        ["iverilog", "-g2012", "-o", str(sim_bin), str(tb), str(rtl)],
        capture_output=True, text=True, timeout=timeout,
    )
    result["stderr"] = compile.stderr
    if compile.returncode != 0 or not sim_bin.exists():
        result["error_summary"] = _summarize_compile_errors(compile.stderr) \
            or "iverilog failed without a parseable error message"
        return result
    result["compile_ok"] = True

    # ---- 2) run with vvp ----
    run = subprocess.run(
        ["vvp", str(sim_bin)],
        capture_output=True, text=True, timeout=timeout,
        cwd=example_dir,
    )
    result["stdout"] = run.stdout
    result["stderr"] += run.stderr
    result["stage"] = "run"

    if "TEST PASSED" in run.stdout:
        result["run_ok"] = True
        result["passed"] = True
        return result

    # runtime failure
    result["error_summary"] = (
        _summarize_runtime_fails(run.stdout)
        or "simulation finished but did not print TEST PASSED"
    )
    return result


# ---------- CLI for quick manual runs ----------

if __name__ == "__main__":
    import json
    import sys

    if len(sys.argv) != 2:
        print("usage: run_sim.py <example_dir>", file=sys.stderr)
        sys.exit(2)

    res = run_sim(sys.argv[1])
    # Pretty short report; full logs available in stdout/stderr fields
    print(json.dumps({
        "passed": res["passed"],
        "stage": res["stage"],
        "rtl": res["rtl"],
        "error_summary": res["error_summary"],
    }, indent=2, ensure_ascii=False))
    sys.exit(0 if res["passed"] else 1)

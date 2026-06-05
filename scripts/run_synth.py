"""Run yosys synthesis on an example directory.

Same convention as run_sim.py:
  examples/<name>/
    <name>.v          ← RTL
    tb_<name>.v       ← ignored here

Public entry point: run_synth(example_dir) -> dict
"""

from __future__ import annotations

import re
import subprocess
from pathlib import Path


def _find_rtl(example_dir: Path) -> Path:
    rtl = [f for f in example_dir.glob("*.v") if not f.name.startswith("tb_")]
    if len(rtl) != 1:
        raise FileNotFoundError(f"{example_dir}: expected exactly one RTL file, got {rtl}")
    return rtl[0]


_TOP_RE = re.compile(r"^\s*module\s+([A-Za-z_]\w*)", re.MULTILINE)


def _extract_top(rtl_path: Path) -> str:
    src = rtl_path.read_text()
    m = _TOP_RE.search(src)
    if not m:
        raise ValueError(f"no `module` declaration found in {rtl_path}")
    return m.group(1)


_CELLS_RE = re.compile(r"Number of cells:\s+(\d+)")
_WIRES_RE = re.compile(r"Number of wires:\s+(\d+)")


def _extract_stats(stdout: str) -> dict:
    """Return the LAST stat block (the post-synth one). Yosys may print stats twice."""
    cells = _CELLS_RE.findall(stdout)
    wires = _WIRES_RE.findall(stdout)
    return {
        "cells": int(cells[-1]) if cells else None,
        "wires": int(wires[-1]) if wires else None,
    }


def _summarize_synth_errors(stdout: str, stderr: str, max_lines: int = 5) -> str:
    """Yosys writes most errors to stdout, prefixed with 'ERROR:'."""
    combined = (stdout + "\n" + stderr).splitlines()
    hits = [ln for ln in combined if ln.startswith("ERROR") or "syntax error" in ln.lower()]
    if hits:
        return "\n".join(hits[:max_lines]).strip()
    # fall back: tail
    tail = [ln for ln in combined if ln.strip()][-max_lines:]
    return "\n".join(tail).strip()


def run_synth(example_dir: str | Path, timeout: int = 60) -> dict:
    """Run yosys `read_verilog → synth → stat` on the RTL.

    Returns a dict with these keys (always present):
        passed:           bool
        top:              str  (top module name)
        cells:            int | None  (post-synth cell count)
        wires:            int | None
        error_summary:    short, agent-friendly explanation when not passed
        stdout:           full yosys stdout
        stderr:           full yosys stderr
    """
    example_dir = Path(example_dir).resolve()
    rtl = _find_rtl(example_dir)
    top = _extract_top(rtl)

    result: dict = {
        "passed": False,
        "top": top,
        "rtl": rtl.name,
        "cells": None,
        "wires": None,
        "error_summary": "",
        "stdout": "",
        "stderr": "",
    }

    cmd = [
        "yosys",
        "-p", f"read_verilog {rtl}; synth -top {top}; stat",
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    result["stdout"] = proc.stdout
    result["stderr"] = proc.stderr

    # yosys returncode is unreliable: it can be 0 even after printing ERROR:.
    # Detect failure by looking for ERROR: lines explicitly.
    combined = proc.stdout + "\n" + proc.stderr
    has_error = any(ln.startswith("ERROR") for ln in combined.splitlines())

    if proc.returncode != 0 or has_error:
        result["error_summary"] = _summarize_synth_errors(proc.stdout, proc.stderr)
        return result

    stats = _extract_stats(proc.stdout)
    result.update(stats)
    if stats["cells"] is None:
        result["error_summary"] = "yosys returned 0 but no cell count was found"
        return result

    result["passed"] = True
    return result


if __name__ == "__main__":
    import json
    import sys

    if len(sys.argv) != 2:
        print("usage: run_synth.py <example_dir>", file=sys.stderr)
        sys.exit(2)

    res = run_synth(sys.argv[1])
    print(json.dumps({
        "passed": res["passed"],
        "top": res["top"],
        "cells": res["cells"],
        "wires": res["wires"],
        "error_summary": res["error_summary"],
    }, indent=2, ensure_ascii=False))
    sys.exit(0 if res["passed"] else 1)

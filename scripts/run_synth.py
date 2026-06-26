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
    # 综合只需要 RTL，不需要 testbench；所以这里忽略所有 tb_ 开头的 Verilog 文件。
    # 项目约定每个 example 目录正好有一个可综合 RTL，避免 Yosys top 选择变得模糊。
    rtl = [f for f in example_dir.glob("*.v") if not f.name.startswith("tb_")]
    if len(rtl) != 1:
        raise FileNotFoundError(f"{example_dir}: expected exactly one RTL file, got {rtl}")
    return rtl[0]


# 从 Verilog 源码里提取第一个 module 名称，作为 Yosys synth -top 的顶层模块。
_TOP_RE = re.compile(r"^\s*module\s+([A-Za-z_]\w*)", re.MULTILINE)


def _extract_top(rtl_path: Path) -> str:
    src = rtl_path.read_text(encoding="utf-8")
    m = _TOP_RE.search(src)
    if not m:
        raise ValueError(f"no `module` declaration found in {rtl_path}")
    return m.group(1)


# Yosys stat 输出里会包含 Number of cells / Number of wires。
# 这些是最粗粒度的综合规模指标，可用于 batch 报告统计。
_CELLS_RE = re.compile(r"(?:Number of cells:\s+|^\s*)(\d+)\s+cells\b", re.MULTILINE)
_WIRES_RE = re.compile(r"(?:Number of wires:\s+|^\s*)(\d+)\s+wires\b", re.MULTILINE)


def _extract_stats(stdout: str) -> dict:
    """Return the LAST stat block (the post-synth one). Yosys may print stats twice."""
    # Yosys 可能在不同阶段打印多次 stat；最后一次通常才是 synth 后结果。
    cells = _CELLS_RE.findall(stdout)
    wires = _WIRES_RE.findall(stdout)
    return {
        "cells": int(cells[-1]) if cells else None,
        "wires": int(wires[-1]) if wires else None,
    }


def _summarize_synth_errors(stdout: str, stderr: str, max_lines: int = 5) -> str:
    """Yosys writes most errors to stdout, prefixed with 'ERROR:'."""
    # Yosys 的报错不一定都在 stderr；很多 ERROR 会写到 stdout。
    # 所以这里把 stdout/stderr 合并，再提取最关键的错误行给 repair prompt 使用。
    combined = (stdout + "\n" + stderr).splitlines()
    hits = [ln for ln in combined if ln.startswith("ERROR") or "syntax error" in ln.lower()]
    if hits:
        return "\n".join(hits[:max_lines]).strip()
    # 如果没有明显 ERROR，就保留最后几行非空日志，方便人工或 agent 判断。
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
    # run_synth 是 agent flow 的第二道自动验收关：仿真通过后，再确认 RTL 能被综合。
    # 返回值同样是结构化 dict，便于写进 JSON report 或反馈给 Claude repair。
    example_dir = Path(example_dir).resolve()
    rtl = _find_rtl(example_dir)
    top = _extract_top(rtl)

    # 默认先假设综合失败；只有 Yosys 无错误且成功提取到 cell count 时才标记 passed=True。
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

    # Yosys 一次执行三个步骤：读取 Verilog、按 top 综合、打印统计信息。
    # 这里不读 testbench，因为 testbench 不是可综合设计的一部分。
    cmd = [
        "yosys",
        "-p", f"read_verilog {rtl}; synth -top {top}; stat",
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    result["stdout"] = proc.stdout
    result["stderr"] = proc.stderr

    # yosys returncode is unreliable: it can be 0 even after printing ERROR:.
    # Detect failure by looking for ERROR: lines explicitly.
    # 这也是 harness 的职责：不要只相信外部工具返回码，要把工具行为转换成更可靠的判断。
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
    # 命令行模式只打印短报告；完整 Yosys 日志保留在 run_synth() 返回 dict 中。
    print(json.dumps({
        "passed": res["passed"],
        "top": res["top"],
        "cells": res["cells"],
        "wires": res["wires"],
        "error_summary": res["error_summary"],
    }, indent=2, ensure_ascii=False))
    sys.exit(0 if res["passed"] else 1)

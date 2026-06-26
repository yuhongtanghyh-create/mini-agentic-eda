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
    # 本项目约定 examples/<name>/ 目录里只有一个 RTL 和一个 testbench。
    # 这样 agent_generate.py 只需要传目录，不需要额外告诉仿真脚本具体文件名。
    v_files = sorted(example_dir.glob("*.v"))
    tb_files = [f for f in v_files if f.name.startswith("tb_")]
    rtl_files = [f for f in v_files if not f.name.startswith("tb_")]
    if len(tb_files) != 1 or len(rtl_files) != 1:
        raise FileNotFoundError(
            f"{example_dir}: expected exactly one RTL and one tb_ file, "
            f"got rtl={rtl_files} tb={tb_files}"
        )
    return rtl_files[0], tb_files[0]


# iverilog 的常见报错格式是 path/file.v:line: message。
# 把这个模式提取出来后，可以给 repair prompt 一个短而明确的错误摘要。
_COMPILE_ERR = re.compile(r"^([\w./-]+\.v):(\d+):\s*(.*)$", re.MULTILINE)


def _summarize_compile_errors(stderr: str, max_lines: int = 5) -> str:
    """Pull a few file:line: msg lines out of iverilog stderr."""
    # 编译日志可能很长；这里只保留前几条 file:line 报错，方便 Claude 定位语法/连接问题。
    hits = _COMPILE_ERR.findall(stderr)
    if not hits:
        # 如果 stderr 不符合常见格式，就退而求其次保留前几行非空日志。
        lines = [ln for ln in stderr.splitlines() if ln.strip()]
        return "\n".join(lines[:max_lines]).strip()
    out = []
    for f, ln, msg in hits[:max_lines]:
        out.append(f"{Path(f).name}:{ln}: {msg.strip()}")
    return "\n".join(out)


def _summarize_runtime_fails(stdout: str, max_lines: int = 5) -> str:
    """Pull lines starting with FAIL or containing 'FAILED:' from vvp stdout."""
    # testbench 运行失败时，最有价值的是 FAIL 行和 TEST FAILED 汇总行。
    # 这些行通常包含 got= / expected=，能直接告诉 Claude 功能逻辑哪里错了。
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
    # run_sim 是 agent flow 的第一道自动验收关：先编译，再运行 testbench。
    # 返回值不是原始命令输出，而是包含 passed/stage/error_summary 的结构化结果。
    example_dir = Path(example_dir).resolve()
    rtl, tb = _find_sources(example_dir)
    sim_bin = example_dir / "sim"
    if sim_bin.exists():
        sim_bin.unlink()

    # 默认先假设失败；后面只有编译和运行都满足条件时才改成 passed=True。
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
    # 先用 iverilog 把 testbench 和 RTL 编译成仿真可执行文件 sim。
    # 如果这里失败，通常是 Verilog 语法、端口连接、module 名称等静态问题。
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
    # 编译通过后再用 vvp 执行 testbench；功能正确与否由 testbench 自己打印结果。
    run = subprocess.run(
        ["vvp", str(sim_bin)],
        capture_output=True, text=True, timeout=timeout,
        cwd=example_dir,
    )
    result["stdout"] = run.stdout
    result["stderr"] += run.stderr
    result["stage"] = "run"

    # 本项目把 TEST PASSED 作为仿真成功的统一协议。
    # 这就是为什么 agent_generate.py 的 system prompt 要强制生成 self-checking testbench。
    if "TEST PASSED" in run.stdout:
        result["run_ok"] = True
        result["passed"] = True
        return result

    # 如果能编译但没有通过 testbench，就说明是运行期功能失败。
    # error_summary 会尽量保留 FAIL / TEST FAILED 行，供下一轮 Claude repair 使用。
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
    # 命令行模式只打印短报告；完整 stdout/stderr 仍保留在 run_sim() 的返回 dict 中。
    print(json.dumps({
        "passed": res["passed"],
        "stage": res["stage"],
        "rtl": res["rtl"],
        "error_summary": res["error_summary"],
    }, indent=2, ensure_ascii=False))
    sys.exit(0 if res["passed"] else 1)

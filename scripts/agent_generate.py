"""Generate a small Verilog example with Claude, then run sim+synth."""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

# Anthropic 官方 Python SDK。这里只依赖官方 SDK，不走 OpenAI-compatible shim。
# API key 不写进代码，SDK 会自动从环境变量 ANTHROPIC_API_KEY 读取。
#注释的注释：Anthropic 官方出品的 Python 代码库，用来在 Python 程序里便捷调用 Claude 大模型（Opus/Sonnet/Haiku），不用自己手写网络请求对接 API 接口。
try:
    import anthropic
except ImportError:  # pragma: no cover
    anthropic = None

# 本项目自己的 EDA harness：把 iverilog/vvp/yosys 包成 agent 友好的 Python 函数。
from run_sim import run_sim
from run_synth import run_synth


PROJECT_ROOT = Path(__file__).resolve().parents[1]

# 默认使用 Opus 4.8；也可以通过环境变量 ANTHROPIC_MODEL 或 CLI --model 覆盖。
DEFAULT_MODEL = os.environ.get("ANTHROPIC_MODEL", "claude-opus-4-8")

# Verilog module identifier 的基本合法性检查，防止路径名/模块名里出现奇怪字符。
MODULE_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")

# Claude 的输出必须符合这个 JSON Schema。
# 这比单纯在 prompt 里说“请输出 JSON”更强：API 会约束返回内容的结构。
DESIGN_OUTPUT_SCHEMA = {
    "type": "object",
    "properties": {
        "rtl_source": {"type": "string"},
        "tb_source": {"type": "string"},
    },
    "required": ["rtl_source", "tb_source"],
    "additionalProperties": False,
}

# system prompt 是稳定规则：告诉 Claude 本项目的 Verilog 风格、testbench 风格和输出格式。
# 它与每次具体任务无关，所以适合放在 system 里，并加 cache_control 做 prompt caching。
SYSTEM_PROMPT = """You generate tiny, correct Verilog examples for mini-agentic-eda.

Return exactly one JSON object and no markdown. The JSON object must have exactly these string fields:
- rtl_source
- tb_source

Hard requirements:
- The RTL module name must exactly match the requested module name.
- The RTL must be synthesizable Verilog accepted by yosys `read_verilog` without `-sv`.
- Do not use SystemVerilog-only RTL features such as logic, always_ff, always_comb, interfaces, packages, or unique case.
- The testbench module name must be tb_<module_name>.
- The testbench must instantiate the DUT and be self-checking.
- The testbench must print TEST PASSED only when all checks pass.
- The testbench must print TEST FAILED: <n> errors when any check fails.
- FAIL lines should include got= and expected= values whenever possible.
- The testbench must terminate with $finish and must not depend on waveform inspection.
- Keep the design small enough for a first-pass EDA agent demo.
"""


def _text_from_response(response: Any) -> str:
    # Claude Messages API 返回的是 content blocks，不一定只有 text。
    # 这里仅提取 text block；thinking block / tool block 不参与源码解析。
    parts: list[str] = []
    for block in response.content:
        if block.type == "text":
            parts.append(block.text)
    return "".join(parts).strip()


def _extract_json_object(text: str) -> dict[str, str]:
    # 虽然 API 已经用了 JSON Schema，但本地再做一次校验更稳。
    # 这样即使模型误包 markdown fence，或者未来关闭 structured output，也能给出清晰错误。
    text = text.strip()
    if text.startswith("```"):
        text = re.sub(r"^```(?:json)?\s*", "", text)
        text = re.sub(r"\s*```$", "", text).strip()

    decoder = json.JSONDecoder()
    for match in re.finditer(r"\{", text):
        try:
            obj, _ = decoder.raw_decode(text[match.start():])
        except json.JSONDecodeError:
            continue
        if isinstance(obj, dict):
            if set(obj) != {"rtl_source", "tb_source"}:
                raise ValueError("Claude JSON must contain exactly rtl_source and tb_source")
            rtl = obj.get("rtl_source")
            tb = obj.get("tb_source")
            if isinstance(rtl, str) and isinstance(tb, str) and rtl.strip() and tb.strip():
                return {"rtl_source": rtl.strip() + "\n", "tb_source": tb.strip() + "\n"}
            raise ValueError("Claude JSON fields rtl_source and tb_source must be non-empty strings")
    raise ValueError("Claude response did not contain a JSON object with rtl_source and tb_source")


def _call_claude(client: Any, model: str, messages: list[dict[str, Any]]) -> tuple[str, Any]:
    # 这里是真正的 Claude API 调用。
    # 使用 stream 是为了避免长输出时 HTTP 请求等待过久；最后用 get_final_message() 拿完整响应。
    with client.messages.stream(
        model=model,
        max_tokens=64000,
        # adaptive thinking：让模型自己决定内部推理强度，不再手写固定 thinking budget。
        thinking={"type": "adaptive"},
        output_config={
            # effort 控制模型在任务上的努力程度。这里是代码生成 + 修复任务，用 high。
            "effort": "high",
            # structured output：要求 Claude 返回符合 DESIGN_OUTPUT_SCHEMA 的 JSON。
            "format": {
                "type": "json_schema",
                "schema": DESIGN_OUTPUT_SCHEMA,
            },
        },
        system=[{
            "type": "text",
            "text": SYSTEM_PROMPT,
            # prompt caching 断点：稳定的 system prompt 可被缓存复用。
            # 当前 prompt 较短，所以实际 cache tokens 可能为 0，但结构已经预留好。
            "cache_control": {"type": "ephemeral"},
        }],
        messages=messages,
    ) as stream:
        for _ in stream:
            pass
        response = stream.get_final_message()
    return _text_from_response(response), response


def _usage_summary(response: Any) -> dict[str, int | None]:
    # usage 用来记录 token 消耗和 prompt cache 命中情况，后续 batch 统计会汇总这些字段。
    usage = response.usage
    return {
        "input_tokens": getattr(usage, "input_tokens", None),
        "cache_creation_input_tokens": getattr(usage, "cache_creation_input_tokens", None),
        "cache_read_input_tokens": getattr(usage, "cache_read_input_tokens", None),
        "output_tokens": getattr(usage, "output_tokens", None),
    }


def _write_design(example_dir: Path, module_name: str, design: dict[str, str]) -> tuple[Path, Path]:
    # 将 Claude 生成的 RTL/testbench 落盘到 examples/<module_name>/。
    # 后续 run_sim/run_synth 都只认这个目录约定。
    rtl_path = example_dir / f"{module_name}.v"
    tb_path = example_dir / f"tb_{module_name}.v"
    rtl_path.write_text(design["rtl_source"])
    tb_path.write_text(design["tb_source"])
    return rtl_path, tb_path


def _inject_failure(design: dict[str, str], module_name: str, mode: str) -> dict[str, str]:
    # 故障注入只用于验证 repair loop，不是正常生成路径的一部分。
    # corrupt_module_name 会故意破坏 RTL module 名称，让 testbench 实例化失败。
    if mode == "none":
        return design
    if mode != "corrupt_module_name":
        raise ValueError(f"unsupported failure injection mode: {mode}")

    broken = dict(design)
    replacement = f"module {module_name}_broken"
    broken["rtl_source"], count = re.subn(
        rf"\bmodule\s+{re.escape(module_name)}\b",
        replacement,
        broken["rtl_source"],
        count=1,
    )
    if count != 1:
        raise ValueError(f"could not inject failure: module {module_name} declaration not found")
    return broken


def _display_path(path: Path) -> str:
    # 用于报告打印：优先显示相对项目根目录的路径，便于阅读。
    try:
        return str(path.relative_to(PROJECT_ROOT))
    except ValueError:
        return str(path)


def _utc_now() -> str:
    # 统一使用 UTC 时间，避免不同机器/时区下报告不可比较。
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def _make_report_path(module_name: str) -> Path:
    # 每次运行都会生成一个独立 JSON 报告，文件名包含时间戳和模块名。
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    return PROJECT_ROOT / "results" / "runs" / f"{stamp}_{module_name}.json"


def _save_report(path: Path, report: dict[str, Any]) -> None:
    # 运行过程中多次落盘报告，即使中途失败，也能看到失败发生在哪一轮。
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")


def _brief_sim_result(sim_result: dict[str, Any]) -> dict[str, Any]:
    # run_sim 返回完整 stdout/stderr；报告里只保留 agent 和人最关心的摘要字段。
    return {
        "passed": sim_result["passed"],
        "stage": sim_result["stage"],
        "compile_ok": sim_result.get("compile_ok"),
        "run_ok": sim_result.get("run_ok"),
        "rtl": sim_result.get("rtl"),
        "tb": sim_result.get("tb"),
        "error_summary": sim_result["error_summary"],
    }


def _brief_synth_result(synth_result: dict[str, Any] | None) -> dict[str, Any] | None:
    # 只有仿真通过后才综合；如果仿真失败，synth_result 为 None。
    if synth_result is None:
        return None
    return {
        "passed": synth_result["passed"],
        "top": synth_result["top"],
        "rtl": synth_result.get("rtl"),
        "cells": synth_result["cells"],
        "wires": synth_result["wires"],
        "error_summary": synth_result["error_summary"],
    }


def _make_initial_prompt(module_name: str, spec: str) -> str:
    # 初始 user prompt：放每次变化的任务信息，包括 module 名称和自然语言规格。
    return f"""Module name: {module_name}

Specification:
{spec}

Generate the RTL and self-checking testbench now. Return only the JSON object."""


def _make_repair_prompt(module_name: str, sim_result: dict[str, Any], synth_result: dict[str, Any] | None, design: dict[str, str]) -> str:
    # 修复 prompt：把失败摘要和当前源码反馈给 Claude。
    # 关键设计点：不给 Claude 大段原始日志，只给 harness 压缩后的 error_summary。
    payload = {
        "module_name": module_name,
        "simulation": {
            "passed": sim_result.get("passed"),
            "stage": sim_result.get("stage"),
            "error_summary": sim_result.get("error_summary"),
        },
        "synthesis": None if synth_result is None else {
            "passed": synth_result.get("passed"),
            "top": synth_result.get("top"),
            "cells": synth_result.get("cells"),
            "wires": synth_result.get("wires"),
            "error_summary": synth_result.get("error_summary"),
        },
        "current_rtl_source": design["rtl_source"],
        "current_tb_source": design["tb_source"],
    }
    return "The generated design failed verification. Fix it and return only the corrected JSON object.\n\n" + json.dumps(payload, indent=2)


def _prepare_output_dir(path: Path, force: bool) -> None:
    # 默认不覆盖已有 example，避免误删已有实验；只有 --force 时才删除重建。
    if path.exists():
        if not force:
            raise FileExistsError(f"{path} already exists; pass --force to overwrite it")
        shutil.rmtree(path)
    path.mkdir(parents=True)


def generate_and_verify(module_name: str, spec: str, out_root: Path, model: str, max_repairs: int, force: bool, inject_failure: str) -> int:
    # 主流程：生成 -> 写文件 -> 仿真 -> 综合 -> 必要时修复 -> 记录报告。
    if anthropic is None:
        print("ERROR: anthropic SDK not installed. Run: pip3 install --user anthropic", file=sys.stderr)
        return 2
    if not os.environ.get("ANTHROPIC_API_KEY"):
        print("ERROR: ANTHROPIC_API_KEY is not set.", file=sys.stderr)
        return 2
    if not MODULE_RE.fullmatch(module_name):
        print("ERROR: --name must be a valid Verilog module identifier", file=sys.stderr)
        return 2

    example_dir = out_root / module_name
    _prepare_output_dir(example_dir, force)

    report_path = _make_report_path(module_name)
    run_report: dict[str, Any] = {
        "module_name": module_name,
        "spec": spec,
        "model": model,
        "max_repairs": max_repairs,
        "failure_injection": inject_failure,
        "output_dir": _display_path(example_dir),
        "started_at": _utc_now(),
        "completed_at": None,
        "status": "running",
        "attempts": [],
    }
    _save_report(report_path, run_report)

    client = anthropic.Anthropic()
    messages: list[dict[str, Any]] = [{"role": "user", "content": _make_initial_prompt(module_name, spec)}]

    # max_repairs 是“失败后的修复次数”，所以总尝试次数是 1 + max_repairs。
    for attempt in range(max_repairs + 1):
        print(f"Claude generation attempt {attempt + 1}/{max_repairs + 1} using {model}...")
        attempt_report: dict[str, Any] = {
            "attempt": attempt + 1,
            "started_at": _utc_now(),
            "usage": None,
            "parse_error": None,
            "injected_failure": None,
            "files": None,
            "simulation": None,
            "synthesis": None,
        }
        run_report["attempts"].append(attempt_report)

        # 1) 调 Claude 生成或修复 RTL/testbench。
        text, response = _call_claude(client, model, messages)
        usage = _usage_summary(response)
        attempt_report["usage"] = usage
        print("usage:", json.dumps(usage, ensure_ascii=False))

        # 2) 解析并校验 Claude 返回的 JSON 源码包。
        try:
            design = _extract_json_object(text)
        except ValueError as exc:
            attempt_report["parse_error"] = str(exc)
            _save_report(report_path, run_report)
            if attempt >= max_repairs:
                run_report["status"] = "failed_parse"
                run_report["completed_at"] = _utc_now()
                _save_report(report_path, run_report)
                print(f"report: {_display_path(report_path)}")
                print(f"ERROR: {exc}", file=sys.stderr)
                return 1
            messages.append({"role": "assistant", "content": text})
            messages.append({"role": "user", "content": f"Your last response was not valid output: {exc}. Return only the JSON object."})
            continue

        # 3) 可选故障注入，用于验证 repair loop 是否真的能修。
        if attempt == 0 and inject_failure != "none":
            design = _inject_failure(design, module_name, inject_failure)
            attempt_report["injected_failure"] = inject_failure
            print(f"injected failure: {inject_failure}")

        # 4) 写入 examples/<module>/，形成 EDA 工具可读取的真实文件。
        rtl_path, tb_path = _write_design(example_dir, module_name, design)
        attempt_report["files"] = {
            "rtl": _display_path(rtl_path),
            "testbench": _display_path(tb_path),
        }
        print(f"wrote {_display_path(rtl_path)}")
        print(f"wrote {_display_path(tb_path)}")

        # 5) 先仿真，仿真通过才综合。
        # 这符合硬件开发习惯：功能不对时，面积/网表统计没有意义。
        sim_result = run_sim(example_dir)
        synth_result = run_synth(example_dir) if sim_result["passed"] else None
        attempt_report["simulation"] = _brief_sim_result(sim_result)
        attempt_report["synthesis"] = _brief_synth_result(synth_result)
        verification_report = {
            "example": _display_path(example_dir),
            "simulation": attempt_report["simulation"],
            "synthesis": attempt_report["synthesis"],
        }
        print(json.dumps(verification_report, indent=2, ensure_ascii=False))
        _save_report(report_path, run_report)

        # 6) 成功出口：仿真和综合都通过，整个任务完成。
        if sim_result["passed"] and synth_result and synth_result["passed"]:
            run_report["status"] = "passed"
            run_report["completed_at"] = _utc_now()
            run_report["attempts_used"] = attempt + 1
            _save_report(report_path, run_report)
            print(f"report: {_display_path(report_path)}")
            print("DONE: generated design passed simulation and synthesis")
            return 0

        # 7) 失败出口：已经没有修复预算。
        if attempt >= max_repairs:
            run_report["status"] = "failed_verification"
            run_report["completed_at"] = _utc_now()
            run_report["attempts_used"] = attempt + 1
            _save_report(report_path, run_report)
            print(f"report: {_display_path(report_path)}")
            print("ERROR: generated design still failed after repair budget", file=sys.stderr)
            return 1

        # 8) 修复闭环：把失败结果和当前源码追加进对话历史，进入下一轮 Claude 调用。
        messages.append({"role": "assistant", "content": text})
        messages.append({"role": "user", "content": _make_repair_prompt(module_name, sim_result, synth_result, design)})

    return 1


def main() -> int:
    # CLI 入口：让这个脚本既能被人手动运行，也能被 run_batch.py 子进程调用。
    parser = argparse.ArgumentParser(description="Generate, simulate, and synthesize one small Verilog example with Claude.")
    parser.add_argument("--name", required=True, help="Verilog module name and output example directory name")
    parser.add_argument("--spec", required=True, help="Natural-language module specification")
    parser.add_argument("--out-root", type=Path, default=PROJECT_ROOT / "examples", help="Directory that will contain the generated example")
    parser.add_argument("--model", default=DEFAULT_MODEL, help=f"Claude model to use (default: {DEFAULT_MODEL})")
    parser.add_argument("--max-repairs", type=int, default=1, help="Number of repair attempts after the first generation")
    parser.add_argument("--inject-failure", choices=["none", "corrupt_module_name"], default="none", help="Inject a controlled first-attempt failure for repair-loop testing")
    parser.add_argument("--force", action="store_true", help="Overwrite an existing output example directory")
    args = parser.parse_args()

    return generate_and_verify(
        module_name=args.name,
        spec=args.spec,
        out_root=args.out_root.resolve(),
        model=args.model,
        max_repairs=max(0, args.max_repairs),
        force=args.force,
        inject_failure=args.inject_failure,
    )


if __name__ == "__main__":
    sys.exit(main())

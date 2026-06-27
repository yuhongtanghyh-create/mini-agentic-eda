# Mini Agentic EDA Flow

Mini Agentic EDA Flow is a small end-to-end agentic hardware generation pipeline. It asks an LLM to generate Verilog RTL plus a self-checking testbench, runs real EDA tools, feeds compact failure summaries back into the agent, and records batch-level experiment reports.

The project is intentionally small, but it is built as a real system loop rather than a one-shot demo:

```text
natural-language spec
  -> LLM-generated RTL + testbench
  -> iverilog/vvp simulation
  -> optional repair prompt
  -> yosys synthesis
  -> JSON/CSV experiment report
```

## Current Status

MVP complete. The flow can generate, verify, repair, synthesize, batch-run, and summarize small Verilog experiments.

Implemented milestones:

- Day 1: toolchain setup and first module (`counter`)
- Day 2: self-checking examples (`adder`, `alu`, `traffic_fsm`)
- Day 3: Python harness for agent-friendly simulation and synthesis feedback
- Day 4: Claude API smoke test and first agent generation script
- Day 5: controlled repair-loop validation with injected first-attempt failure
- Day 6: batch generation and statistics reporting
- Final MVP: external batch configs plus JSON/CSV experiment reports

## Why This Exists

Hardware tools are powerful but noisy: synthesis logs can be hundreds of lines, simulator failures often need source-level context, and LLMs should not directly manage raw subprocess details. This project wraps EDA tools into small structured interfaces that an agent can use safely:

- `run_sim(example_dir) -> dict`: compile and run a self-checking testbench, then return `passed`, `stage`, and `error_summary`.
- `run_synth(example_dir) -> dict`: run Yosys synthesis and return `passed`, `top`, `cells`, `wires`, and `error_summary`.
- `agent_generate.py`: call the LLM, write generated files, run the tools, and repair failed attempts.
- `run_batch.py`: schedule multiple tasks and aggregate pass rate, repairs, token use, and synthesized size.

## Results

The repository currently contains 38 example module directories, 36 single-run reports, and 7 batch reports.

| Experiment | Model | Result | Main takeaway |
|---|---|---:|---|
| Final MVP smoke batch | `claude-opus-4-8` | 3/3 passed | End-to-end generate/sim/synth/report flow works. |
| Next-stage benchmark | `claude-opus-4-8` | 7/7 passed | Covers MUX, decoder, priority encoder, shift register, FIFO, FSM, and CDC pulse synchronizer. |
| Sonnet next-stage benchmark | `claude-sonnet-4-6` | 7/7 passed | Similar synthesized size to Opus on this small benchmark. |
| Repair pressure, no repair | `claude-sonnet-4-6` | 0/3 passed | Injected module-name failures stop at compile failure without repair. |
| Repair pressure, one repair | `claude-sonnet-4-6` | 3/3 passed | One repair attempt recovers all injected structural failures. |
| Short-prompt Sonnet benchmark | `claude-sonnet-4-6` | 7/7 passed | Shorter specs kept pass rate stable and reduced token use by about 35%. |

Representative report files:

- `results/batches/20260606T082817Z_final_mvp.json`
- `results/batches/20260607T035113Z_next_stage.json`
- `results/batches/20260607T094850Z_repair_pressure_one_repair_sonnet.json`
- `results/batches/20260607T133840Z_next_stage_short_sonnet.json`

## Layout

```text
mini-agentic-eda/
|-- configs/         # Batch task lists
|-- docs/            # Notes, terminology, and application summary
|-- examples/        # Verilog examples, one folder per module
|-- results/         # JSON/CSV experiment reports
`-- scripts/         # Python harness and agent scripts
```

## Requirements

Required local tools:

- Python 3.10+
- Icarus Verilog: `iverilog` and `vvp`
- Yosys: `yosys`
- Anthropic Python SDK
- `ANTHROPIC_API_KEY` for LLM generation

Install the Python dependency:

```bash
python3 -m pip install -r requirements.txt
```

Set the API key outside the repository:

```bash
export ANTHROPIC_API_KEY="sk-ant-..."
```

The default model is `claude-opus-4-8`. Override it with either `ANTHROPIC_MODEL` or `--model`.

### Windows Toolchain Setup

The recommended Windows setup is the YosysHQ OSS CAD Suite, which includes `yosys`, `iverilog`, `vvp`, and `gtkwave`.

This local checkout was verified with:

- OSS CAD Suite release: `2026-06-26`
- Yosys: `0.66+154`
- Icarus Verilog: `14.0`
- Python: `3.13.14`
- Anthropic SDK: `0.112.0`

Download the Windows x64 package from the OSS CAD Suite release page, then extract it under:

```text
tools/oss-cad-suite/oss-cad-suite/
```

`tools/` is ignored by git because the toolchain is large and machine-local.

After extraction, run commands through the helper wrapper:

```bat
scripts\with_oss_cad.cmd python scripts\run_sim.py examples\counter
scripts\with_oss_cad.cmd python scripts\run_synth.py examples\counter
```

Or set PATH manually for the current terminal:

```bat
set PATH=%CD%\tools\oss-cad-suite\oss-cad-suite\bin;%CD%\tools\oss-cad-suite\oss-cad-suite\lib;%PATH%
```

## Quick Run

Run an existing example through simulation and synthesis:

```bash
python3 scripts/run_sim.py examples/counter
python3 scripts/run_synth.py examples/counter
```

Check Claude API connectivity:

```bash
python3 scripts/test_claude.py
```

Generate and verify a new small module:

```bash
python3 scripts/agent_generate.py \
  --name edge_detector \
  --spec "Generate a rising-edge detector with inputs clk, rst_n, sig and output pulse. pulse should be high for one cycle after sig rises." \
  --max-repairs 1
```

Each agent run writes a JSON report under `results/runs/` with the prompt, model, token usage, simulation result, synthesis result, and repair attempts.

Test the repair loop with a controlled first-attempt failure:

```bash
python3 scripts/agent_generate.py \
  --name repair_loop_demo \
  --spec "Generate a purely combinational two-input XOR gate module with inputs a and b and output y." \
  --max-repairs 1 \
  --inject-failure corrupt_module_name
```

Run a reproducible batch from a task config:

```bash
python3 scripts/run_batch.py \
  --tasks configs/day6_smoke_tasks.json \
  --label final_mvp \
  --force
```

## Local Smoke Test Results

The current Windows checkout passes these local smoke tests after enabling OSS CAD Suite:

| Example | Simulation | Synthesis | Cells | Wires |
|---|---:|---:|---:|---:|
| `counter` | pass | pass | 10 | 7 |
| `short_mux4` | pass | pass | 3 | 5 |
| `short_simple_fifo` | pass | pass | 132 | 89 |
| `short_pulse_synchronizer` | pass | pass | 7 | 12 |
| `next_onehot_fsm` | pass | pass | 12 | 12 |

`scripts/test_claude.py` requires a real `ANTHROPIC_API_KEY` and makes a network request to Anthropic, so run it manually only after confirming the key is set.

## Notes and Limits

- The generated modules are intentionally small. This is a workflow MVP, not a replacement for full production verification.
- Current repair-pressure tests use controlled injected failures; more natural bug classes are a good next step.
- The CDC pulse synchronizer benchmark is a low-frequency event synchronizer test, not a proof of arbitrary-rate pulse transfer.
- Passing self-checking testbenches does not imply exhaustive formal correctness.

## Next Steps

- Add stronger randomized FIFO tests.
- Add more natural repair benchmarks such as reset polarity, port direction, and functional mismatch errors.
- Add formal checks with open-source tools such as SymbiYosys for selected modules.
- Compare prompt styles and model choices on harder RTL tasks.

## License

MIT License. See `LICENSE` for details.

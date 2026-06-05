# Mini Agentic EDA Flow

A tiny end-to-end pipeline that lets an LLM agent generate, simulate, debug, and synthesize small Verilog modules.

## Status

Day 1 — toolchain + first module: counter (4-bit synchronous counter).

- Simulation: `iverilog` + `vvp`
- Synthesis: `yosys`

## Layout

```
mini-agentic-eda/
├── examples/        # Verilog demos (one folder per module)
│   └── counter/
├── scripts/         # Python harness (Day 3+)
├── results/         # Experiment results
└── docs/            # Diagrams, notes
```

## Quick run

```bash
cd examples/counter
iverilog -o sim tb_counter.v counter.v && vvp sim
yosys -p "read_verilog counter.v; synth -top counter; stat"
```

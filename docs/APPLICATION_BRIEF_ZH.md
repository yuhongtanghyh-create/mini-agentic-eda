# Agentic4Systems 报名简介草稿

## 项目一句话

我做了一个 Mini Agentic EDA Flow：让大模型 agent 根据自然语言规格生成 Verilog RTL 和自检式 testbench，并自动调用 Icarus Verilog 与 Yosys 完成仿真、综合、失败修复和批量实验统计。

## 可以放进报名表的简介

我最近完成了一个 Mini Agentic EDA Flow 项目，尝试把大模型从“代码生成器”推进到能调用真实硬件工具链的 agent。系统可以根据自然语言规格生成 Verilog RTL 和 self-checking testbench，自动调用 Icarus Verilog 做仿真、调用 Yosys 做综合，并在失败时将压缩后的错误摘要反馈给模型进行修复。项目支持批量 benchmark、JSON/CSV 实验报告、token 和 cells/wires 统计。

目前项目已经在 MUX、decoder、priority encoder、shift register、FIFO、FSM、CDC pulse synchronizer 等小型硬件任务上完成验证，并做了 repair loop、模型对比和 prompt 简化实验。一个代表性实验中，repair pressure 测试在无 repair 时 0/3 通过，允许一次 repair 后 3/3 恢复，说明 agent 能根据工具反馈完成闭环修复。我希望在 Agentic4Systems 中继续学习如何组织智能体、接入更复杂的 EDA/系统工具链，并把 AI 真正用于软硬件系统构建，而不只是停留在普通 Demo。

## 项目亮点

- 把 `iverilog/vvp/yosys` 封装成 agent 友好的 Python harness。
- 使用 self-checking testbench，让机器自动判断仿真是否通过。
- 在失败时只反馈 `error_summary`，避免把大段工具日志直接塞进上下文。
- 支持从配置文件批量运行任务，并输出 JSON/CSV 实验报告。
- 已做 Opus/Sonnet 对比、repair pressure test、prompt 简化实验。

## 下一步计划

- 增强 FIFO、FSM、CDC 等任务的 testbench 覆盖。
- 加入更自然的 repair benchmark，例如 reset 极性错误、端口方向错误、功能 got/expected mismatch。
- 尝试引入形式验证工具，对部分模块做更强的正确性检查。
- 扩展到更复杂的 RTL 模块和多 agent 分工流程。

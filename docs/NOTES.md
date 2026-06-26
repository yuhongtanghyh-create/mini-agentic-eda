# 工作笔记 / 重要提示

## 1. 核心设计哲学（Day 3 总结）

> 1. **agent 不能直接看几百行 yosys 日志**——上下文会爆。harness 必须先帮它把日志压缩成关键信息。
> 2. **agent 也不该直接调 subprocess**——那是 harness 的事。agent 只看到一个 `run_sim()` 函数。
> 3. **失败比成功更重要**——harness 必须能从 stderr 里提炼出"第几行什么错误"，因为 Day 5 的修复循环就靠这个反馈。
>
> 这就是工程上"**把工具封装成 agent 友好的接口**"。

记住这条。整个 mini-agentic-eda 项目的所有设计取舍，都是在贯彻这一点。

---

## 2. 术语表（项目里反复出现的英文词）

| 词 | 中文 | 在本项目里指什么 |
|---|---|---|
| **agent** | 智能体 | 调用 LLM + 工具来完成任务的程序，能"看反馈再行动"，不是单次问答 |
| **harness** | 工具支架 / 测试支架 | 把 EDA 工具（iverilog/yosys）包成 Python 函数，给 agent 当"手"用。原意"马具"——拴在工具外面 |
| **subprocess** | 子进程 | Python 标准库 `subprocess` 模块，用来从 Python 启动外部程序（这里就是启动 iverilog/yosys/vvp） |
| **stdout** | 标准输出 | 程序正常打印的内容，比如 vvp 仿真打印的 `q = 5`、`TEST PASSED` |
| **stderr** | 标准错误 | 程序打印错误信息的通道，比如 iverilog 的语法错误 `adder.v:3: syntax error` |
| **log** | 日志 | 程序运行过程的文字记录，对 EDA 工具来说就是 stdout+stderr 合在一起 |
| **error_summary** | 错误摘要 | harness 从几百行 log 里提炼出来的几行关键信息，喂给 agent 用 |
| **context** | 上下文 | LLM 一次能看到的所有文字（提问 + 历史 + 工具反馈），有上限，所以日志不能整块丢进去 |
| **prompt** | 提示词 | 你给 LLM 的输入文本 |
| **DUT** | Design Under Test，被测设计 | 就是被 testbench 测的那个 RTL 模块 |
| **RTL** | Register-Transfer Level | 寄存器传输级硬件描述（Verilog 写的就是 RTL） |
| **netlist / 网表** | 综合后的电路结构描述 | 由门电路和触发器组成的电路网络 |
| **interface / 接口** | 函数对外暴露的形状 | `run_sim(dir) -> dict` 就是一个接口 |
| **observe-act loop** | 观察-行动循环 | agent 的核心模式：动作 → 看结果 → 决定下一步 |

---

## 3. `run_sim` / `run_synth` 参数详解

### `run_sim(example_dir, timeout=30)`

**参数：**
- `example_dir` (str | Path)：一个目录路径，目录里必须正好有一个 RTL（如 `counter.v`）和一个 testbench（如 `tb_counter.v`）。函数会自动找它们，**你不用手动指定哪个文件是 RTL、哪个是 tb**。
- `timeout` (int, 默认 30 秒)：仿真最长跑多久；卡住了就杀掉。

**返回的 dict 字段：**
- `passed` (bool)：仿真是否通过（编译成功 + 运行时打印了 `TEST PASSED`）
- `stage` (str)：失败发生在哪一步——`"compile"` 或 `"run"`
- `compile_ok` / `run_ok` (bool)：每一步是否通过
- `error_summary` (str)：几行话总结失败原因，**这个是给 agent 看的**
- `stdout` / `stderr` (str)：完整原始日志，**这个是给人 debug 看的**
- `rtl` / `tb` (str)：被识别出的源文件名

### `run_synth(example_dir, timeout=60)`

**参数：**
- `example_dir`：同上，会自动找 RTL（忽略 `tb_` 开头的文件）。
- `timeout` (60 秒)：综合可能更慢，所以默认值更大。

**返回的 dict 字段：**
- `passed` (bool)：综合是否通过
- `top` (str)：从 `module xxx` 自动提取的顶层模块名
- `cells` (int | None)：综合后总单元数（≈ 面积指标）
- `wires` (int | None)：综合后线网数
- `error_summary` (str)：失败时的简短摘要
- `stdout` / `stderr` (str)：完整原始日志

为什么返回 dict 而不是花哨的 class？因为 dict 天然能转 JSON，可以直接序列化进 prompt、写文件、做评测表。简单可组合永远胜过封装漂亮。

---

## 4. testbench 是怎么判断"正常运行"的？

**这是整个项目最重要的一个概念，必须搞清楚。**

### 简短答案

> testbench **不解析波形**。它是一段"自己算正确答案 → 自己跟仿真结果比 → 自己打印结论"的程序。harness 只看它最后打印的那行字。

### 为什么不解析波形？

波形（VCD 文件）是给**人**看的——你用 gtkwave 打开 `counter.vcd`，肉眼判断对不对。这种方式：
- 慢（人要逐周期看）
- 不可重复（每次得人盯着）
- 没法自动化（agent 看不懂图像）

所以现代仿真验证的标准做法是 **"self-checking testbench"（自检式 testbench）**。

### 自检式 testbench 的三层结构

以 `tb_adder.v` 为例：

```verilog
task check(input [3:0] ea, input [3:0] eb, input ec);
    reg [4:0] expected;
    begin
        a = ea; b = eb; cin = ec;     // 1) 喂激励给 DUT
        #1;                            // 2) 等组合逻辑稳定
        expected = ea + eb + ec;       // 3) testbench 自己算"金标准"
        if ({cout, sum} !== expected) begin   // 4) 自己比对
            $display("FAIL: ...");     // 5) 不对就记录
            errors = errors + 1;
        end
    end
endtask
```

逻辑链：

```
testbench 给 a/b/cin       → DUT 算 sum/cout
       ↓                          ↓
  testbench 自己用 +              ↓
  算出 expected                   ↓
       └──────── if !== ─────────┘
                 错就 errors++
```

最后：

```verilog
if (errors == 0) $display("TEST PASSED");
else             $display("TEST FAILED: %0d errors", errors);
```

### "金标准"从哪来？

testbench 的金标准（expected）通常有几种来源：

1. **直接用语言级运算符**（最常见）：比如 adder 用 `ea + eb + ec`、ALU 用 `ea & eb`——硬件做的事情，软件也能做，结果应该一致。
2. **写一段参考模型**：复杂模块（比如浮点单元）用一个简单 Python/C 模型预先算好结果，存成文件，仿真时读出来比对。
3. **断言**（assertion）：不算具体值，但断言"某个性质成立"，比如"FIFO 不可能 full 和 empty 同时为 1"。

我们 Day 2 的四个 testbench **都用了第 1 种**——最朴素也最有效。

### 那波形还有用吗？

有！波形是 **debug 用**。流程通常是：

```
1) 跑仿真 → "TEST FAILED: 5 errors"     ← harness 自动判断
2) 打开 counter.vcd，用 gtkwave 看波形   ← 人/agent 进一步定位 bug
3) 修代码，再跑                          ← 回到 1
```

agent 时代有变化：agent 看不懂图像波形，所以更依赖：
- 失败时 `$display` 打印**当时的关键信号值**（`got=X expected=Y`）
- 这就是为什么我们的 FAIL 行总是带着 `got=` 和 `expected=`

### 一句话原则

> 让 testbench **替机器把判断做完**，只输出一句结论。波形给人，结论给机器。

---

## 5. Claude API 接入指南（Day 4 用）

### 准备

```bash
# 1. 安装 SDK
pip3 install --user anthropic

# 2. 把 API key 放到环境变量（不要写进代码！）
echo 'export ANTHROPIC_API_KEY="sk-ant-xxx-你的key"' >> ~/.bashrc
source ~/.bashrc

# 3. 验证
echo $ANTHROPIC_API_KEY    # 应该打印出 key 的前缀
```

`~/.bashrc` 里这行的好处：每次开 WSL 自动加载，不用手动输。

### 测试连通性

写一个小脚本 `scripts/test_claude.py`：

```python
import os
from anthropic import Anthropic

client = Anthropic()  # 自动读 ANTHROPIC_API_KEY
msg = client.messages.create(
    model="claude-sonnet-4-6",   # Day 4 默认用 Sonnet 4.6，便宜够用
    max_tokens=200,
    messages=[{"role": "user", "content": "Say hi in one short sentence."}],
)
print(msg.content[0].text)
```

跑：`python3 scripts/test_claude.py`

如果报 401 → key 没读到。报 quota → 账户余额。报正常文本 → 通了。

### 模型选哪个？

| 模型 | 适合场景 | 我们 Day 4 默认 |
|---|---|---|
| `claude-haiku-4-5-20251001` | 最快最便宜，简单生成够用 | 备选 |
| `claude-sonnet-4-6` | 综合性价比最高，写 Verilog 没问题 | ✅ 推荐 |
| `claude-opus-4-7` | 最强但贵，复杂 RTL 才考虑 | Day 5/6 修复难题时用 |

### 安全提醒

- API key **绝不**进 git（`.gitignore` 已经挡住 `.env`，但别手抖把 key 写代码里）
- 跑实验有花费——Day 4 的 4 个任务，Sonnet 4.6 总成本通常 < 1 元

---

## 6. 组件总览与当前进度（2026-06-06）

### 6.1 核心脚本组件

| 组件 | 角色 | 主要职责 |
|---|---|---|
| `scripts/agent_generate.py` | 单任务 agent loop | 调 Claude 生成 RTL/testbench，写入 `examples/`，调用仿真和综合，失败后构造 repair prompt，并保存单次 run report。 |
| `scripts/run_batch.py` | 批量实验调度器 | 读取任务列表，逐个调用 `agent_generate.py`，收集每个任务的结果，统计 pass rate、repair、token、cells/wires，并输出 batch 报告。 |
| `scripts/run_sim.py` | 仿真 harness | 自动找到 RTL 和 `tb_` testbench，调用 `iverilog` 编译、`vvp` 运行，检查 `TEST PASSED`，并把失败日志压缩成 `error_summary`。 |
| `scripts/run_synth.py` | 综合 harness | 自动找到 RTL，提取 top module，调用 `yosys read_verilog → synth → stat`，检查是否可综合，并提取 cells/wires 作为规模指标。 |
| `scripts/test_claude.py` | API smoke test | 检查 `ANTHROPIC_API_KEY`、Anthropic SDK 和最小 Claude API 请求是否正常。 |

核心关系可以记成：

```text
agent_generate.py = 单个题目的完整闭环
run_batch.py      = 多个题目的实验管理
run_sim.py        = 功能仿真验收
run_synth.py      = 可综合性和面积粗统计验收
test_claude.py    = Claude API 环境检查
```

### 6.2 项目支撑组件

| 目录/文件 | 角色 | 主要职责 |
|---|---|---|
| `configs/` | 实验输入配置 | 保存 batch 任务清单，例如模块名、自然语言 spec、repair 次数、是否注入故障。 |
| `examples/` | Verilog 样例输出 | 每个子目录对应一个模块，通常包含 `<name>.v` 和 `tb_<name>.v`。 |
| `results/runs/` | 单任务详细报告 | 记录某个模块一次 agent run 的完整过程，包括每轮 usage、parse error、仿真、综合和 repair 情况。 |
| `results/batches/` | 批量实验汇总报告 | 记录一组任务的整体表现，输出 JSON 和 CSV，便于复盘、比较模型和做表格展示。 |
| `README.md` | 项目总入口 | 说明 MVP 状态、目录结构、快速运行命令和最终 batch 结果。 |

`configs/` 和 `results/` 的关系：

```text
configs/*.json 定义要考 agent 哪些题
        ↓
run_batch.py 批量调度
        ↓
agent_generate.py 逐题执行
        ↓
results/runs/*.json 保存单题过程
        ↓
results/batches/*.json + *.csv 保存整体表现
```

### 6.3 目前为止的工作进度

当前项目已经完成一个可运行的 Mini Agentic EDA MVP：

1. 能从自然语言 spec 生成小型 Verilog RTL 和 self-checking testbench。
2. 能用本地 `iverilog + vvp` 自动判断功能仿真是否通过。
3. 能用 `yosys` 自动判断 RTL 是否可综合，并统计 cells/wires。
4. 能在仿真或综合失败时，把压缩后的错误摘要反馈给 Claude 进行 repair。
5. 能通过故障注入 `corrupt_module_name` 验证 repair loop 确实生效。
6. 能批量运行多个任务，并生成 JSON/CSV 实验报告。
7. 已对 `agent_generate.py`、`run_sim.py` 和 `run_synth.py` 补充中文教学注释，便于后续复习和讲解。
8. 已将 `test_claude.py` 的默认模型配置统一为读取 `ANTHROPIC_MODEL`，默认使用 `claude-opus-4-8`。

最终 MVP batch 已验证：

```text
3/3 tasks passed
1 个任务经过 repair 后通过
总 input tokens: 2,343
总 output tokens: 1,922
总 synthesized cells: 5
```

这说明项目已经不只是“跑一个 demo”，而是具备了最基本的 agentic EDA 实验能力：

```text
任务配置 → 生成 → 验证 → 修复 → 综合 → 统计 → 报告
```

### 6.4 Next-stage batch 结果（2026-06-07）

已运行扩展任务集 `configs/next_stage_tasks.json`，覆盖组合逻辑、时序逻辑、小型 FIFO、FSM 和 CDC pulse synchronizer。

```text
7/7 tasks passed
0 个任务需要 repair
总 input tokens: 3,174
总 output tokens: 21,269
总 synthesized cells: 233
平均 cells/task: 33.29
```

逐任务结果：

| task | passed | attempts | cells | wires |
|---|---:|---:|---:|---:|
| `next_mux4` | yes | 1 | 3 | 5 |
| `next_decoder2to4` | yes | 1 | 8 | 7 |
| `next_priority_encoder4` | yes | 1 | 6 | 6 |
| `next_shift_register4` | yes | 1 | 8 | 6 |
| `next_simple_fifo` | yes | 1 | 189 | 116 |
| `next_onehot_fsm` | yes | 1 | 12 | 12 |
| `next_pulse_synchronizer` | yes | 1 | 7 | 12 |

报告文件：

```text
results/batches/20260607T035113Z_next_stage.json
results/batches/20260607T035113Z_next_stage.csv
```

这轮结果说明：当前 agent 已经稳定覆盖小型组合逻辑、基础时序逻辑、小型 FSM、简单 FIFO 和基础 CDC 同步器。`next_simple_fifo` 和 `next_pulse_synchronizer` 的 output tokens 明显较高，后续如果做成本优化，应优先关注这类复杂任务。

### 6.5 质量抽查结果（2026-06-07）

已抽查 `next_simple_fifo` 和 `next_pulse_synchronizer` 的 RTL/testbench。

`next_simple_fifo` 结论：结果比较可靠。RTL 使用 4-entry memory、读写指针和 count；testbench 覆盖了 reset、空读、单次写读、写满、满时写入被忽略、读后再写、普通同时读写、空时同时读写和满时同时读写。当前规格下通过结果可信。需要注意：它采用“full 时即使同周期 read，也不接受 write”的语义；如果后续想要常见的 full+read 同周期允许写入，需要在 spec 中明确说明。

`next_pulse_synchronizer` 结论：RTL 结构正确，是 source toggle + destination two-flop synchronizer + edge detect。testbench 能检查低频、间隔足够的 source pulse 是否在 dst 域产生单周期 pulse，也检查了重复脉冲和额外脉冲。但它不能证明高频连续 source pulse 不丢失；无握手 toggle synchronizer 本身也不保证捕获过密事件。该任务通过应理解为“低频事件同步器通过”，不是“任意速率 pulse 可靠传输”。

### 6.6 模型对比实验：Opus vs Sonnet（2026-06-07）

已使用同一组 next-stage spec 做模型对比。为避免覆盖 Opus baseline，Sonnet 任务使用 `sonnet_` 前缀模块名，配置文件为 `configs/next_stage_sonnet_tasks.json`。

| model | batch | passed | repaired | input tokens | output tokens | cells total | avg cells |
|---|---|---:|---:|---:|---:|---:|---:|
| `claude-opus-4-8` | `results/batches/20260607T035113Z_next_stage.json` | 7/7 | 0 | 3,174 | 21,269 | 233 | 33.29 |
| `claude-sonnet-4-6` | `results/batches/20260607T074405Z_next_stage_sonnet.json` | 7/7 | 0 | 5,225 | 28,587 | 233 | 33.29 |

逐任务硬件规模基本一致：MUX、decoder、priority encoder、shift register、FSM 均相同；FIFO 为 Sonnet 190 cells / 117 wires，对比 Opus 189 cells / 116 wires；pulse synchronizer 为 Sonnet 6 cells / 11 wires，对比 Opus 7 cells / 12 wires。

结论：在当前 next-stage benchmark 上，两者都能一次通过，没有触发 repair。Sonnet 本轮 token 消耗更高，但硬件规模没有明显劣化。这个 benchmark 对模型能力区分度还不够，因为所有任务对两个模型都偏容易。

### 6.7 Repair pressure test：`corrupt_module_name`

本轮用 3 个代表性任务做 repair 压力测试：MUX、simple FIFO、pulse synchronizer。两组任务只改变 `max_repairs`，都注入 `corrupt_module_name`，用于确认 repair loop 是否能从可控的 compile failure 恢复。

| model | config | report | pass | attempted repairs | repaired | input tokens | output tokens |
|---|---|---|---:|---:|---:|---:|---:|
| `claude-sonnet-4-6` | `configs/repair_pressure_no_repair_tasks.json` | `results/batches/20260607T094329Z_repair_pressure_no_repair_sonnet.json` | 0/3 | 0 | 0 | 1,369 | 16,205 |
| `claude-sonnet-4-6` | `configs/repair_pressure_one_repair_tasks.json` | `results/batches/20260607T094850Z_repair_pressure_one_repair_sonnet.json` | 3/3 | 3 | 3 | 10,060 | 19,871 |

no-repair 组全部停在 compile failure，error 都是 testbench 找不到被注入改坏后的 module type。one-repair 组 3 个任务全部在第二次 attempt 通过，`repair_used=true`，说明当前 repair loop 对这种结构化失败是有效且必要的。

代价也很明确：允许一次 repair 后 input tokens 从 1,369 增加到 10,060，output tokens 从 16,205 增加到 19,871。这个实验主要证明 repair 机制价值，不代表自然错误率，因为失败是人工注入的。

### 6.8 Prompt 简化实验（2026-06-07）

已创建短版 spec benchmark：`configs/next_stage_short_sonnet_tasks.json`。它保留 next-stage 的 7 类任务，但把自然语言 spec 压短，并使用 `short_` 前缀模块名，避免覆盖详细版结果。

运行结果：

```text
7/7 tasks passed
0 个任务需要 repair
总 input tokens: 3,380
总 output tokens: 18,829
总 synthesized cells: 234
平均 cells/task: 33.43
```

报告文件：

```text
results/batches/20260607T133840Z_next_stage_short_sonnet.json
results/batches/20260607T133840Z_next_stage_short_sonnet.csv
```

和详细版 Sonnet benchmark 对比：

| benchmark | passed | repaired | input tokens | output tokens | cells total | avg cells |
|---|---:|---:|---:|---:|---:|---:|
| detailed Sonnet | 7/7 | 0 | 5,225 | 28,587 | 233 | 33.29 |
| short Sonnet | 7/7 | 0 | 3,380 | 18,829 | 234 | 33.43 |

结论：短 prompt 在当前 benchmark 上没有降低通过率，也没有增加 repair，input tokens 下降约 35.3%，output tokens 下降约 34.1%，硬件规模基本不变。因此短 prompt 可以作为后续默认实验风格的候选。

但仍需注意：通过率不变不等于 testbench 强度一定不变。下一步应抽查 `short_simple_fifo` 和 `short_pulse_synchronizer` 的 RTL/testbench，确认 spec 变短没有导致验证覆盖明显变弱。

### 6.9 当前收尾状态（2026-06-07）

今天已完成：

1. 跑通 next-stage 扩展任务集，7/7 一次通过。
2. 抽查 `next_simple_fifo` 和 `next_pulse_synchronizer`，确认结果基本可信，并记录 CDC 低频事件前提。
3. 完成 Opus vs Sonnet 模型对比，两者均 7/7 通过，当前 benchmark 对模型区分度不足。
4. 完成 repair pressure test，证明 `corrupt_module_name` 这类结构化错误在无 repair 时 0/3，通过一次 repair 后 3/3 恢复。
5. 完成 prompt 简化实验，短 prompt 在 Sonnet 上仍 7/7 通过，并显著降低 token。

下一次继续时建议从这里开始：

1. 抽查 `short_simple_fifo` 和 `short_pulse_synchronizer` 的 RTL/testbench，判断短 prompt 是否削弱验证强度。
2. 如果抽查可靠，把短 prompt 风格固定为默认 benchmark 写法。
3. 再考虑更自然的 repair 测试，例如 reset 极性错误、端口方向错误、语义 got/expected mismatch，而不是只测模块名错误。
4. 如果扩展项目能力，优先加强 testbench，例如 FIFO 随机序列、CDC 事件间隔约束、FSM 非法状态测试。

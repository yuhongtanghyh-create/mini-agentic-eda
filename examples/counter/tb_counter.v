// tb_counter.v
// counter 的 testbench：负责生成时钟、复位、记录输出、检查正确性。
// testbench 不是要被综合成芯片的代码，它只在仿真器里跑。
// 所以 testbench 里可以用 initial、$display、#delay 等"非可综合"语法。

`timescale 1ns / 1ps   // 时间单位 / 时间精度：1 个 # 单位 = 1ns

module tb_counter;

    // testbench 里把 DUT 的 input 声明成 reg（我们能赋值），
    // 把 DUT 的 output 声明成 wire（我们只读）。
    reg        clk;
    reg        rst_n;
    wire [3:0] q;

    // 实例化被测模块（DUT）
    counter dut (
        .clk   (clk),
        .rst_n (rst_n),
        .q     (q)
    );

    // ---- 1. 时钟发生器 ----
    // initial 块只跑一次。先把 clk 设为 0。
    // 然后用 always 让它每 5ns 翻一次 → 周期 10ns，频率 100MHz。
    initial clk = 0;
    always  #5 clk = ~clk;

    // ---- 2. 复位 + 激励 + 自动检查 ----
    initial begin
        // 准备波形文件，方便用 gtkwave 打开看
        $dumpfile("counter.vcd");
        $dumpvars(0, tb_counter);

        // 初始化
        rst_n = 0;             // 一开始保持复位
        #12 rst_n = 1;         // 12ns 之后释放复位（覆盖一两个时钟边沿）

        // 跑 20 个时钟周期看看
        repeat (20) @(posedge clk);

        // 简单"金标准"检查：复位释放后第 N 个 posedge，q 应该是 N-? 之类。
        // 这一步先不严格检查，只打印，让你肉眼对照。
        $display("[%0t] simulation done, last q = %0d", $time, q);
        $finish;
    end

    // ---- 3. 实时打印每个周期的 q ----
    // %0t = 当前仿真时间，%0d = 十进制整数
    always @(posedge clk) begin
        $display("[%0t] q = %0d", $time, q);
    end

endmodule

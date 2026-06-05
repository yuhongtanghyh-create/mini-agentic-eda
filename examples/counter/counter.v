// counter.v
// 一个 4-bit 同步计数器：每个时钟上升沿 +1；rst_n 为低时清零。
// 这是最经典的"时序逻辑"例子。

module counter (
    input  wire       clk,    // 时钟信号
    input  wire       rst_n,  // 低有效复位（rst_n=0 时计数器清零）
    output reg  [3:0] q       // 4-bit 输出：取值 0~15，溢出后回到 0
);

    // always @(posedge clk or negedge rst_n) 表示：
    //   - 时钟上升沿，或
    //   - rst_n 下降沿
    // 这个 block 就会被触发执行。
    // 这是描述触发器（flip-flop）的标准写法。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            q <= 4'b0000;        // 复位：把 q 清零
        else
            q <= q + 1'b1;       // 否则每个时钟 +1
    end
    // 注意是 <= （非阻塞赋值），这是时序逻辑的规矩。
    // 阻塞赋值 = 是组合逻辑用的。

endmodule

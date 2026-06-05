`timescale 1ns/1ps

// 自检版 counter testbench：复位释放后逐拍比对 q
module tb_counter;
    reg        clk;
    reg        rst_n;
    wire [3:0] q;
    integer    i;
    integer    errors = 0;

    counter dut (.clk(clk), .rst_n(rst_n), .q(q));

    initial clk = 0;
    always  #5 clk = ~clk;

    initial begin
        $dumpfile("counter.vcd");
        $dumpvars(0, tb_counter);

        // 在第一个 posedge 之前释放复位（异步复位，rst_n=0 时 q 始终为 0）
        rst_n = 0;
        #2 rst_n = 1;     // 在 t=2ns 释放，第一个 posedge 在 t=5ns

        // 复位释放后第一个 posedge：q 变成 1（因为 0 -> +1）
        // 之后每拍 +1，到 15 后回卷
        for (i = 1; i <= 32; i = i + 1) begin
            @(posedge clk); #1;
            if (q !== i[3:0]) begin
                $display("FAIL @ step %0d: q=%0d expected=%0d", i, q, i[3:0]);
                errors = errors + 1;
            end
        end

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
endmodule

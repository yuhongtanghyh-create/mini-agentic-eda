`timescale 1ns/1ps
module tb_adder;
    reg  [3:0] a, b;
    reg        cin;
    wire [3:0] sum;
    wire       cout;
    integer    errors = 0;

    adder dut (.a(a), .b(b), .cin(cin), .sum(sum), .cout(cout));

    // 自检任务：把 DUT 输出和"金标准"（直接用 + 算）比
    task check(input [3:0] ea, input [3:0] eb, input ec);
        reg [4:0] expected;
        begin
            a = ea; b = eb; cin = ec;
            #1; // 等组合逻辑稳定
            expected = ea + eb + ec;
            if ({cout, sum} !== expected) begin
                $display("FAIL: a=%0d b=%0d cin=%0d  got=%0d expected=%0d",
                         ea, eb, ec, {cout,sum}, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        // 几个固定用例 + 一些随机
        check(4'd0,  4'd0,  1'b0);
        check(4'd7,  4'd8,  1'b0);
        check(4'd15, 4'd1,  1'b0);   // 进位
        check(4'd15, 4'd15, 1'b1);   // 极端

        repeat (20) check($random, $random, $random);

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
endmodule

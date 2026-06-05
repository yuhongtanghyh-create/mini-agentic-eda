`timescale 1ns/1ps
module tb_traffic_fsm;
    reg        clk;
    reg        rst_n;
    wire [2:0] light;
    integer    errors = 0;

    traffic_fsm dut(.clk(clk), .rst_n(rst_n), .light(light));

    // 时钟
    initial clk = 0;
    always  #5 clk = ~clk;

    // 期望序列：RED 3 拍 → GREEN 3 拍 → YELLOW 3 拍 → RED ...
    // 每个状态用 cnt=0,1,2 三个时钟周期。
    task expect_light(input [2:0] e, input [127:0] tag);
        begin
            if (light !== e) begin
                $display("FAIL @ %0t (%0s): light=%b expected=%b", $time, tag, light, e);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        rst_n = 0;
        @(posedge clk); @(posedge clk);
        rst_n = 1;

        // 复位后应当是 RED
        @(posedge clk); #1; expect_light(3'b100, "after-reset");

        // 等 3 拍切到 GREEN
        repeat (3) @(posedge clk); #1; expect_light(3'b001, "to-green");

        // 再 3 拍切到 YELLOW
        repeat (3) @(posedge clk); #1; expect_light(3'b010, "to-yellow");

        // 再 3 拍回到 RED
        repeat (3) @(posedge clk); #1; expect_light(3'b100, "back-to-red");

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
endmodule

`timescale 1ns/1ps
module tb_short_shift_register4;
    reg clk;
    reg rst_n;
    reg en;
    reg sin;
    wire [3:0] q;
    integer errors;

    short_shift_register4 dut (
        .clk(clk),
        .rst_n(rst_n),
        .en(en),
        .sin(sin),
        .q(q)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task check_q;
        input [3:0] expected;
        begin
            if (q !== expected) begin
                errors = errors + 1;
                $display("FAIL: q mismatch at time %0t got=%b expected=%b", $time, q, expected);
            end
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 1'b1;
        en = 1'b0;
        sin = 1'b0;

        #1 rst_n = 1'b0;
        #1 check_q(4'b0000);
        #1 rst_n = 1'b1;

        @(negedge clk);
        en = 1'b0;
        sin = 1'b1;
        @(posedge clk);
        #1 check_q(4'b0000);

        @(negedge clk);
        en = 1'b1;
        sin = 1'b1;
        @(posedge clk);
        #1 check_q(4'b0001);

        @(negedge clk);
        sin = 1'b0;
        @(posedge clk);
        #1 check_q(4'b0010);

        @(negedge clk);
        sin = 1'b1;
        @(posedge clk);
        #1 check_q(4'b0101);

        @(negedge clk);
        sin = 1'b1;
        @(posedge clk);
        #1 check_q(4'b1011);

        @(negedge clk);
        en = 1'b0;
        sin = 1'b0;
        @(posedge clk);
        #1 check_q(4'b1011);

        #2 rst_n = 1'b0;
        #1 check_q(4'b0000);
        rst_n = 1'b1;

        @(negedge clk);
        en = 1'b1;
        sin = 1'b0;
        @(posedge clk);
        #1 check_q(4'b0000);

        @(negedge clk);
        sin = 1'b1;
        @(posedge clk);
        #1 check_q(4'b0001);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

`timescale 1ns/1ps

module tb_next_shift_register4;
    reg clk;
    reg rst_n;
    reg en;
    reg sin;
    wire [3:0] q;

    reg [3:0] expected;
    integer errors;

    next_shift_register4 dut (
        .clk(clk),
        .rst_n(rst_n),
        .en(en),
        .sin(sin),
        .q(q)
    );

    always #5 clk = ~clk;

    task check_q;
        input [3:0] exp;
        begin
            #1;
            if (q !== exp) begin
                $display("FAIL q got=%b expected=%b at time %0t", q, exp, $time);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        clk = 0;
        rst_n = 1;
        en = 0;
        sin = 0;
        expected = 4'b0000;
        errors = 0;

        #2;
        rst_n = 0;
        check_q(4'b0000);

        @(negedge clk);
        rst_n = 1;
        check_q(4'b0000);

        en = 1;
        sin = 1;
        @(posedge clk);
        expected = {expected[2:0], sin};
        check_q(expected);

        sin = 0;
        @(posedge clk);
        expected = {expected[2:0], sin};
        check_q(expected);

        sin = 1;
        @(posedge clk);
        expected = {expected[2:0], sin};
        check_q(expected);

        sin = 1;
        @(posedge clk);
        expected = {expected[2:0], sin};
        check_q(expected);

        en = 0;
        sin = 0;
        @(posedge clk);
        check_q(expected);

        sin = 1;
        @(posedge clk);
        check_q(expected);

        en = 1;
        sin = 0;
        @(posedge clk);
        expected = {expected[2:0], sin};
        check_q(expected);

        rst_n = 0;
        #1;
        expected = 4'b0000;
        check_q(expected);

        @(negedge clk);
        rst_n = 1;
        en = 1;
        sin = 1;
        @(posedge clk);
        expected = {expected[2:0], sin};
        check_q(expected);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

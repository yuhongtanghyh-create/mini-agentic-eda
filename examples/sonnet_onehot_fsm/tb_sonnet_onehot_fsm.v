`timescale 1ns/1ps
module tb_sonnet_onehot_fsm;

reg clk;
reg rst_n;
reg start;
reg done;
wire [2:0] state;
integer errors;
integer step;

localparam IDLE = 3'b001;
localparam BUSY = 3'b010;
localparam DONE = 3'b100;

sonnet_onehot_fsm dut (
    .clk(clk),
    .rst_n(rst_n),
    .start(start),
    .done(done),
    .state(state)
);

always #5 clk = ~clk;

task check_state;
    input [2:0] expected;
    begin
        if (state !== expected) begin
            $display("FAIL step=%0d: got=%b expected=%b", step, state, expected);
            errors = errors + 1;
        end
    end
endtask

initial begin
    clk = 0;
    rst_n = 0;
    start = 0;
    done = 0;
    errors = 0;
    step = 0;

    #1;
    step = 1; check_state(IDLE);

    rst_n = 1;
    @(posedge clk); #1;
    step = 2; check_state(IDLE);

    start = 1;
    @(posedge clk); #1;
    step = 3; check_state(BUSY);

    start = 0;
    done = 0;
    @(posedge clk); #1;
    step = 4; check_state(BUSY);

    done = 1;
    @(posedge clk); #1;
    step = 5; check_state(DONE);

    done = 0;
    @(posedge clk); #1;
    step = 6; check_state(IDLE);

    @(posedge clk); #1;
    step = 7; check_state(IDLE);

    start = 1;
    @(posedge clk); #1;
    step = 8; check_state(BUSY);
    start = 0;

    #2;
    rst_n = 0;
    #1;
    step = 9; check_state(IDLE);

    rst_n = 1;
    @(posedge clk); #1;
    step = 10; check_state(IDLE);

    if (errors == 0)
        $display("TEST PASSED");
    else
        $display("TEST FAILED: %0d errors", errors);

    $finish;
end

endmodule

`timescale 1ns/1ps

module tb_next_onehot_fsm;

reg clk;
reg rst_n;
reg start;
reg done;
wire [2:0] state;
integer errors;

next_onehot_fsm dut (
    .clk(clk),
    .rst_n(rst_n),
    .start(start),
    .done(done),
    .state(state)
);

initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
end

task check_state;
    input [2:0] expected;
    begin
        #1;
        if (state !== expected) begin
            $display("FAIL: state mismatch at time %0t got=%b expected=%b", $time, state, expected);
            errors = errors + 1;
        end
    end
endtask

initial begin
    errors = 0;
    rst_n = 1'b1;
    start = 1'b0;
    done = 1'b0;

    #2;
    rst_n = 1'b0;
    #2;
    check_state(3'b001);

    @(negedge clk);
    rst_n = 1'b1;
    start = 1'b0;
    done = 1'b0;
    @(posedge clk);
    check_state(3'b001);

    @(negedge clk);
    start = 1'b1;
    done = 1'b0;
    @(posedge clk);
    check_state(3'b010);

    @(negedge clk);
    start = 1'b0;
    done = 1'b0;
    @(posedge clk);
    check_state(3'b010);

    @(negedge clk);
    start = 1'b0;
    done = 1'b1;
    @(posedge clk);
    check_state(3'b100);

    @(negedge clk);
    start = 1'b0;
    done = 1'b0;
    @(posedge clk);
    check_state(3'b001);

    @(negedge clk);
    start = 1'b1;
    done = 1'b1;
    @(posedge clk);
    check_state(3'b010);

    @(negedge clk);
    rst_n = 1'b0;
    start = 1'b1;
    done = 1'b1;
    #2;
    check_state(3'b001);

    if (errors == 0) begin
        $display("TEST PASSED");
    end else begin
        $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
end

endmodule

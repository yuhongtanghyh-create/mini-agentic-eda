`timescale 1ns/1ps

module tb_edge_detector;

reg clk;
reg rst_n;
reg sig;
wire pulse;
integer errors;

edge_detector dut (
    .clk(clk),
    .rst_n(rst_n),
    .sig(sig),
    .pulse(pulse)
);

always #5 clk = ~clk;

task check_pulse;
    input expected;
    begin
        @(posedge clk);
        #1;
        if (pulse !== expected) begin
            $display("FAIL at time %0t: pulse got=%b expected=%b", $time, pulse, expected);
            errors = errors + 1;
        end
    end
endtask

initial begin
    clk = 1'b0;
    rst_n = 1'b1;
    sig = 1'b0;
    errors = 0;

    #2;
    rst_n = 1'b0;
    #1;
    if (pulse !== 1'b0) begin
        $display("FAIL during reset at time %0t: pulse got=%b expected=%b", $time, pulse, 1'b0);
        errors = errors + 1;
    end

    check_pulse(1'b0);

    rst_n = 1'b1;
    sig = 1'b0;
    check_pulse(1'b0);

    sig = 1'b1;
    check_pulse(1'b1);

    sig = 1'b1;
    check_pulse(1'b0);

    sig = 1'b0;
    check_pulse(1'b0);

    sig = 1'b0;
    check_pulse(1'b0);

    sig = 1'b1;
    check_pulse(1'b1);

    sig = 1'b0;
    check_pulse(1'b0);

    sig = 1'b1;
    check_pulse(1'b1);

    sig = 1'b1;
    check_pulse(1'b0);

    if (errors == 0) begin
        $display("TEST PASSED");
    end else begin
        $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
end

endmodule

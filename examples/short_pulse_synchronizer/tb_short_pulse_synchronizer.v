`timescale 1ns/1ps
module tb_short_pulse_synchronizer;

reg src_clk;
reg src_rst_n;
reg src_pulse;
reg dst_clk;
reg dst_rst_n;
wire dst_pulse;

integer expected_count;
integer observed_count;
integer error_count;
reg prev_dst_pulse;

short_pulse_synchronizer dut (
    .src_clk(src_clk),
    .src_rst_n(src_rst_n),
    .src_pulse(src_pulse),
    .dst_clk(dst_clk),
    .dst_rst_n(dst_rst_n),
    .dst_pulse(dst_pulse)
);

initial begin
    src_clk = 1'b0;
    forever #5 src_clk = ~src_clk;
end

initial begin
    dst_clk = 1'b0;
    forever #7 dst_clk = ~dst_clk;
end

always @(posedge dst_clk or negedge dst_rst_n) begin
    if (!dst_rst_n) begin
        observed_count = 0;
        prev_dst_pulse = 1'b0;
    end else begin
        if (prev_dst_pulse && dst_pulse) begin
            error_count = error_count + 1;
            $display("FAIL: dst_pulse wider than 1 dst_clk cycle, got=%0d expected=%0d", dst_pulse, 0);
        end

        if (dst_pulse) begin
            if (observed_count >= expected_count) begin
                error_count = error_count + 1;
                $display("FAIL: unexpected dst_pulse, got=%0d expected=%0d", observed_count + 1, expected_count);
            end
            observed_count = observed_count + 1;
        end

        prev_dst_pulse = dst_pulse;
    end
end

task send_src_pulse;
begin
    expected_count = expected_count + 1;
    @(negedge src_clk);
    src_pulse = 1'b1;
    @(negedge src_clk);
    src_pulse = 1'b0;
end
endtask

task wait_for_count;
    input integer target;
    integer cycles;
begin
    cycles = 0;
    while ((observed_count < target) && (cycles < 40)) begin
        @(negedge dst_clk);
        cycles = cycles + 1;
    end

    if (observed_count != target) begin
        error_count = error_count + 1;
        $display("FAIL: timeout waiting for synchronized pulse, got=%0d expected=%0d", observed_count, target);
    end
end
endtask

initial begin
    src_rst_n = 1'b0;
    dst_rst_n = 1'b0;
    src_pulse = 1'b0;
    expected_count = 0;
    observed_count = 0;
    error_count = 0;
    prev_dst_pulse = 1'b0;

    #22;
    src_rst_n = 1'b1;
    #9;
    dst_rst_n = 1'b1;

    repeat (3) @(negedge src_clk);
    repeat (3) @(negedge dst_clk);

    send_src_pulse();
    wait_for_count(1);

    repeat (4) @(negedge src_clk);
    send_src_pulse();
    wait_for_count(2);

    repeat (6) @(negedge src_clk);
    send_src_pulse();
    wait_for_count(3);

    repeat (5) @(negedge src_clk);
    send_src_pulse();
    wait_for_count(4);

    repeat (8) @(negedge dst_clk);
    if (observed_count != expected_count) begin
        error_count = error_count + 1;
        $display("FAIL: final pulse count mismatch, got=%0d expected=%0d", observed_count, expected_count);
    end

    if (error_count == 0)
        $display("TEST PASSED");
    else
        $display("TEST FAILED: %0d errors", error_count);

    $finish;
end

endmodule

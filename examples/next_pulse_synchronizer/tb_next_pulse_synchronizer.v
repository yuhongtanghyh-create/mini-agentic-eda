`timescale 1ns/1ps
module tb_next_pulse_synchronizer;

reg src_clk;
reg src_rst_n;
reg src_pulse;
reg dst_clk;
reg dst_rst_n;
wire dst_pulse;

integer errors;
integer src_count;
integer dst_count;
reg prev_dst_pulse;

next_pulse_synchronizer dut (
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

initial begin
    src_count = 0;
    forever begin
        @(posedge src_clk);
        #1;
        if (!src_rst_n) begin
            src_count = 0;
        end else if (src_pulse) begin
            src_count = src_count + 1;
        end
    end
end

initial begin
    dst_count = 0;
    prev_dst_pulse = 1'b0;
    forever begin
        @(posedge dst_clk);
        #1;
        if (!dst_rst_n) begin
            dst_count = 0;
            prev_dst_pulse = 1'b0;
        end else begin
            if (dst_pulse !== 1'b0 && dst_pulse !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL: dst_pulse unknown got=%b expected=0_or_1", dst_pulse);
            end
            if (dst_pulse === 1'b1) begin
                if (prev_dst_pulse === 1'b1) begin
                    errors = errors + 1;
                    $display("FAIL: dst_pulse width got=%0d expected=%0d", 2, 1);
                end
                if ((dst_count + 1) > src_count) begin
                    errors = errors + 1;
                    $display("FAIL: unexpected dst_pulse count got=%0d expected=%0d", dst_count + 1, src_count);
                end
                dst_count = dst_count + 1;
            end
            prev_dst_pulse = dst_pulse;
        end
    end
end

task send_source_pulse;
begin
    @(negedge src_clk);
    src_pulse = 1'b1;
    @(negedge src_clk);
    src_pulse = 1'b0;
end
endtask

task wait_src_count;
    input integer expected;
    input integer max_cycles;
    integer i;
begin
    i = 0;
    while ((src_count < expected) && (i < max_cycles)) begin
        @(posedge src_clk);
        #2;
        i = i + 1;
    end
    if (src_count != expected) begin
        errors = errors + 1;
        $display("FAIL: src_count mismatch got=%0d expected=%0d", src_count, expected);
    end
end
endtask

task wait_dst_count;
    input integer expected;
    input integer max_cycles;
    integer i;
begin
    i = 0;
    while ((dst_count < expected) && (i < max_cycles)) begin
        @(posedge dst_clk);
        #2;
        i = i + 1;
    end
    if (dst_count != expected) begin
        errors = errors + 1;
        $display("FAIL: dst_count mismatch got=%0d expected=%0d", dst_count, expected);
    end
end
endtask

task wait_no_extra;
    input integer cycles;
    input integer expected;
    integer i;
begin
    for (i = 0; i < cycles; i = i + 1) begin
        @(posedge dst_clk);
        #2;
    end
    if (dst_count != expected) begin
        errors = errors + 1;
        $display("FAIL: extra dst_pulse count got=%0d expected=%0d", dst_count, expected);
    end
end
endtask

initial begin
    errors = 0;
    src_rst_n = 1'b0;
    dst_rst_n = 1'b0;
    src_pulse = 1'b0;

    #100;
    @(negedge src_clk);
    src_rst_n = 1'b1;
    @(negedge dst_clk);
    dst_rst_n = 1'b1;

    wait_no_extra(4, 0);

    send_source_pulse;
    wait_src_count(1, 4);
    wait_dst_count(1, 10);
    wait_no_extra(3, 1);

    send_source_pulse;
    wait_src_count(2, 4);
    wait_dst_count(2, 10);
    wait_no_extra(2, 2);

    send_source_pulse;
    repeat (6) @(posedge src_clk);
    send_source_pulse;
    repeat (6) @(posedge src_clk);
    send_source_pulse;
    wait_src_count(5, 4);
    wait_dst_count(5, 30);
    wait_no_extra(5, 5);

    if (errors == 0) begin
        $display("TEST PASSED");
    end else begin
        $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
end

endmodule

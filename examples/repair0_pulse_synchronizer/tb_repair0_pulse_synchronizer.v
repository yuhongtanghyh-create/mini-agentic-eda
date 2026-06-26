`timescale 1ns/1ps

module tb_repair0_pulse_synchronizer;

reg src_clk;
reg src_rst_n;
reg src_pulse;
reg dst_clk;
reg dst_rst_n;
wire dst_pulse;

integer errors;
integer src_event_count;
integer exp_pulse_count;
integer got_pulse_count;

reg model_src_toggle;
reg model_sync_ff1;
reg model_sync_ff2;
reg model_sync_ff2_d;
reg model_dst_pulse;

repair0_pulse_synchronizer dut (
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
    #6;
    forever #7 dst_clk = ~dst_clk;
end

task send_src_pulse;
begin
    @(negedge src_clk);
    src_pulse = 1'b1;
    @(negedge src_clk);
    src_pulse = 1'b0;
end
endtask

always @(posedge src_clk or negedge src_rst_n) begin
    if (!src_rst_n) begin
        model_src_toggle <= 1'b0;
        src_event_count = 0;
    end else if (src_pulse) begin
        model_src_toggle <= ~model_src_toggle;
        src_event_count = src_event_count + 1;
    end
end

always @(posedge dst_clk or negedge dst_rst_n) begin
    if (!dst_rst_n) begin
        model_sync_ff1   <= 1'b0;
        model_sync_ff2   <= 1'b0;
        model_sync_ff2_d <= 1'b0;
        model_dst_pulse  <= 1'b0;
        exp_pulse_count = 0;
    end else begin
        model_sync_ff1   <= model_src_toggle;
        model_sync_ff2   <= model_sync_ff1;
        model_sync_ff2_d <= model_sync_ff2;
        model_dst_pulse  <= model_sync_ff2 ^ model_sync_ff2_d;
        if ((model_sync_ff2 ^ model_sync_ff2_d) == 1'b1)
            exp_pulse_count = exp_pulse_count + 1;
    end
end

always @(posedge dst_clk) begin
    #1;
    if (!dst_rst_n) begin
        if (dst_pulse !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL time=%0t dst_pulse during reset got=%0d expected=%0d", $time, dst_pulse, 1'b0);
        end
    end else begin
        if (dst_pulse !== model_dst_pulse) begin
            errors = errors + 1;
            $display("FAIL time=%0t dst_pulse got=%0d expected=%0d", $time, dst_pulse, model_dst_pulse);
        end
        if (dst_pulse === 1'b1)
            got_pulse_count = got_pulse_count + 1;
    end
end

initial begin
    src_pulse = 1'b0;
    src_rst_n = 1'b0;
    dst_rst_n = 1'b0;
    errors = 0;
    src_event_count = 0;
    exp_pulse_count = 0;
    got_pulse_count = 0;
    model_src_toggle = 1'b0;
    model_sync_ff1 = 1'b0;
    model_sync_ff2 = 1'b0;
    model_sync_ff2_d = 1'b0;
    model_dst_pulse = 1'b0;

    #18;
    src_rst_n = 1'b1;
    #11;
    dst_rst_n = 1'b1;

    repeat (3) @(posedge src_clk);
    send_src_pulse();

    repeat (5) @(posedge src_clk);
    send_src_pulse();

    repeat (6) @(posedge src_clk);
    send_src_pulse();

    repeat (4) @(posedge src_clk);
    send_src_pulse();

    repeat (7) @(posedge src_clk);
    send_src_pulse();

    repeat (20) @(posedge dst_clk);

    if (got_pulse_count !== src_event_count) begin
        errors = errors + 1;
        $display("FAIL final pulse count got=%0d expected=%0d", got_pulse_count, src_event_count);
    end

    if (exp_pulse_count !== src_event_count) begin
        errors = errors + 1;
        $display("FAIL model pulse count got=%0d expected=%0d", exp_pulse_count, src_event_count);
    end

    if (errors == 0)
        $display("TEST PASSED");
    else
        $display("TEST FAILED: %0d errors", errors);

    $finish;
end

endmodule

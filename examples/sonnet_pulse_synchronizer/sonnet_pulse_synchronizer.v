module sonnet_pulse_synchronizer (
    input src_clk,
    input src_rst_n,
    input src_pulse,
    input dst_clk,
    input dst_rst_n,
    output dst_pulse
);
    reg src_toggle;
    reg dst_sync1;
    reg dst_sync2;
    reg dst_sync2_d;

    always @(posedge src_clk or negedge src_rst_n) begin
        if (!src_rst_n)
            src_toggle <= 1'b0;
        else if (src_pulse)
            src_toggle <= ~src_toggle;
    end

    always @(posedge dst_clk or negedge dst_rst_n) begin
        if (!dst_rst_n) begin
            dst_sync1 <= 1'b0;
            dst_sync2 <= 1'b0;
            dst_sync2_d <= 1'b0;
        end else begin
            dst_sync1 <= src_toggle;
            dst_sync2 <= dst_sync1;
            dst_sync2_d <= dst_sync2;
        end
    end

    assign dst_pulse = dst_sync2 ^ dst_sync2_d;
endmodule

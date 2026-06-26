module repair0_pulse_synchronizer_broken(
    input src_clk,
    input src_rst_n,
    input src_pulse,
    input dst_clk,
    input dst_rst_n,
    output reg dst_pulse
);

reg src_toggle;
reg sync_ff1;
reg sync_ff2;
reg sync_ff2_d;

always @(posedge src_clk or negedge src_rst_n) begin
    if (!src_rst_n)
        src_toggle <= 1'b0;
    else if (src_pulse)
        src_toggle <= ~src_toggle;
end

always @(posedge dst_clk or negedge dst_rst_n) begin
    if (!dst_rst_n) begin
        sync_ff1   <= 1'b0;
        sync_ff2   <= 1'b0;
        sync_ff2_d <= 1'b0;
        dst_pulse  <= 1'b0;
    end else begin
        sync_ff1   <= src_toggle;
        sync_ff2   <= sync_ff1;
        sync_ff2_d <= sync_ff2;
        dst_pulse  <= sync_ff2 ^ sync_ff2_d;
    end
end

endmodule

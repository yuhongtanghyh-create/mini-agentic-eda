module edge_detector(
    input clk,
    input rst_n,
    input sig,
    output reg pulse
);

reg sig_d;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sig_d <= 1'b0;
        pulse <= 1'b0;
    end else begin
        pulse <= sig & ~sig_d;
        sig_d <= sig;
    end
end

endmodule

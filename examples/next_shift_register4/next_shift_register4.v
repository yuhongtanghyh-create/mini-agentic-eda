module next_shift_register4(
    input clk,
    input rst_n,
    input en,
    input sin,
    output reg [3:0] q
);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        q <= 4'b0000;
    else if (en)
        q <= {q[2:0], sin};
    else
        q <= q;
end

endmodule

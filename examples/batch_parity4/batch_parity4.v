module batch_parity4(
    input [3:0] x,
    output y
);

assign y = x[0] ^ x[1] ^ x[2] ^ x[3];

endmodule

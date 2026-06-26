module repair0_mux4_broken(
    input [3:0] d,
    input [1:0] sel,
    output y
);
    assign y = d[sel];
endmodule

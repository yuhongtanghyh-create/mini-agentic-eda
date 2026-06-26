module short_mux4(d, sel, y);
  input [3:0] d;
  input [1:0] sel;
  output y;

  assign y = d[sel];
endmodule

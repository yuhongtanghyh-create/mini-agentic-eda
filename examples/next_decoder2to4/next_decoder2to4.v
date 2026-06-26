module next_decoder2to4(a, en, y);
  input [1:0] a;
  input en;
  output [3:0] y;

  assign y = en ? (4'b0001 << a) : 4'b0000;
endmodule

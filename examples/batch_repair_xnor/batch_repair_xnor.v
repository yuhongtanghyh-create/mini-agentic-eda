module batch_repair_xnor(a, b, y);
  input a;
  input b;
  output y;

  assign y = ~(a ^ b);
endmodule

module tb_next_decoder2to4;
  reg [1:0] a;
  reg en;
  wire [3:0] y;
  reg [3:0] expected;
  integer errors;
  integer e;
  integer i;

  next_decoder2to4 dut (
    .a(a),
    .en(en),
    .y(y)
  );

  initial begin
    errors = 0;

    for (e = 0; e < 2; e = e + 1) begin
      for (i = 0; i < 4; i = i + 1) begin
        en = e;
        a = i;
        expected = e ? (4'b0001 << i) : 4'b0000;
        #1;
        if (y !== expected) begin
          $display("FAIL en=%0d a=%0d got=%b expected=%b", en, a, y, expected);
          errors = errors + 1;
        end
      end
    end

    if (errors == 0) begin
      $display("TEST PASSED");
    end else begin
      $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
  end
endmodule

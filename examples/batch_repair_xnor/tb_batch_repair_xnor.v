module tb_batch_repair_xnor;
  reg a;
  reg b;
  wire y;
  integer errors;

  batch_repair_xnor dut (
    .a(a),
    .b(b),
    .y(y)
  );

  task check;
    input ta;
    input tb;
    input expected;
    begin
      a = ta;
      b = tb;
      #1;
      if (y !== expected) begin
        $display("FAIL a=%b b=%b got=%b expected=%b", a, b, y, expected);
        errors = errors + 1;
      end
    end
  endtask

  initial begin
    errors = 0;
    check(1'b0, 1'b0, 1'b1);
    check(1'b0, 1'b1, 1'b0);
    check(1'b1, 1'b0, 1'b0);
    check(1'b1, 1'b1, 1'b1);

    if (errors == 0) begin
      $display("TEST PASSED");
    end else begin
      $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
  end
endmodule

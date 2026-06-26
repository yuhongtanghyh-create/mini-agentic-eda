module tb_batch_mux2;
  reg a;
  reg b;
  reg sel;
  wire y;
  integer errors;

  batch_mux2 dut (
    .a(a),
    .b(b),
    .sel(sel),
    .y(y)
  );

  task check;
    input ta;
    input tb;
    input tsel;
    reg expected;
    begin
      a = ta;
      b = tb;
      sel = tsel;
      expected = tsel ? tb : ta;
      #1;
      if (y !== expected) begin
        $display("FAIL a=%b b=%b sel=%b got=%b expected=%b", a, b, sel, y, expected);
        errors = errors + 1;
      end
    end
  endtask

  initial begin
    errors = 0;

    check(1'b0, 1'b0, 1'b0);
    check(1'b0, 1'b0, 1'b1);
    check(1'b0, 1'b1, 1'b0);
    check(1'b0, 1'b1, 1'b1);
    check(1'b1, 1'b0, 1'b0);
    check(1'b1, 1'b0, 1'b1);
    check(1'b1, 1'b1, 1'b0);
    check(1'b1, 1'b1, 1'b1);

    if (errors == 0) begin
      $display("TEST PASSED");
    end else begin
      $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
  end
endmodule

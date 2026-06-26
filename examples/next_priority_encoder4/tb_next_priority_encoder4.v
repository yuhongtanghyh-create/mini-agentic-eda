module tb_next_priority_encoder4;
  reg [3:0] req;
  wire [1:0] idx;
  wire valid;

  integer i;
  integer errors;
  reg exp_valid;
  reg [1:0] exp_idx;

  next_priority_encoder4 dut (
    .req(req),
    .idx(idx),
    .valid(valid)
  );

  initial begin
    errors = 0;

    for (i = 0; i < 16; i = i + 1) begin
      req = i;
      #1;

      exp_valid = 1'b0;
      exp_idx = 2'b00;
      if (req[3]) begin
        exp_valid = 1'b1;
        exp_idx = 2'b11;
      end else if (req[2]) begin
        exp_valid = 1'b1;
        exp_idx = 2'b10;
      end else if (req[1]) begin
        exp_valid = 1'b1;
        exp_idx = 2'b01;
      end else if (req[0]) begin
        exp_valid = 1'b1;
        exp_idx = 2'b00;
      end

      if (valid !== exp_valid || idx !== exp_idx) begin
        errors = errors + 1;
        $display("FAIL req=%b valid got=%b expected=%b idx got=%b expected=%b", req, valid, exp_valid, idx, exp_idx);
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

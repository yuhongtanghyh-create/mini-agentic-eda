`timescale 1ns/1ps
module tb_sonnet_shift_register4;
  reg clk;
  reg rst_n;
  reg en;
  reg sin;
  wire [3:0] q;
  integer errors;

  sonnet_shift_register4 dut (
    .clk(clk),
    .rst_n(rst_n),
    .en(en),
    .sin(sin),
    .q(q)
  );

  always #5 clk = ~clk;

  task check_q;
    input [3:0] expected;
    begin
      if (q !== expected) begin
        errors = errors + 1;
        $display("FAIL t=%0t got=%b expected=%b", $time, q, expected);
      end
    end
  endtask

  task shift_and_check;
    input serial_in;
    input [3:0] expected;
    begin
      en = 1'b1;
      sin = serial_in;
      @(posedge clk);
      #1;
      check_q(expected);
    end
  endtask

  initial begin
    clk = 1'b0;
    rst_n = 1'b1;
    en = 1'b0;
    sin = 1'b0;
    errors = 0;

    #1;
    rst_n = 1'b0;
    #1;
    check_q(4'b0000);

    en = 1'b1;
    sin = 1'b1;
    @(posedge clk);
    #1;
    check_q(4'b0000);

    en = 1'b0;
    rst_n = 1'b1;
    @(posedge clk);
    #1;
    check_q(4'b0000);

    shift_and_check(1'b1, 4'b0001);
    shift_and_check(1'b0, 4'b0010);
    shift_and_check(1'b1, 4'b0101);
    shift_and_check(1'b1, 4'b1011);

    en = 1'b0;
    sin = 1'b0;
    @(posedge clk);
    #1;
    check_q(4'b1011);

    shift_and_check(1'b0, 4'b0110);

    #2;
    rst_n = 1'b0;
    #1;
    check_q(4'b0000);

    en = 1'b1;
    sin = 1'b1;
    @(posedge clk);
    #1;
    check_q(4'b0000);

    rst_n = 1'b1;
    shift_and_check(1'b1, 4'b0001);

    if (errors == 0)
      $display("TEST PASSED");
    else
      $display("TEST FAILED: %0d errors", errors);

    $finish;
  end
endmodule

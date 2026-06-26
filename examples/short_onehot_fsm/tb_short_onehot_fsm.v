module tb_short_onehot_fsm;
  reg clk;
  reg rst_n;
  reg start;
  reg done;
  wire [2:0] state;
  integer errors;

  localparam [2:0] IDLE = 3'b001;
  localparam [2:0] BUSY = 3'b010;
  localparam [2:0] DONE = 3'b100;

  short_onehot_fsm dut (
    .clk(clk),
    .rst_n(rst_n),
    .start(start),
    .done(done),
    .state(state)
  );

  task check_state;
    input [2:0] expected;
    begin
      if (state !== expected) begin
        errors = errors + 1;
        $display("FAIL time=%0t got=%b expected=%b", $time, state, expected);
      end
    end
  endtask

  initial begin
    clk = 0;
    forever #5 clk = ~clk;
  end

  initial begin
    errors = 0;
    rst_n = 1'b1;
    start = 1'b0;
    done = 1'b0;

    #1;
    rst_n = 1'b0;
    #1;
    check_state(IDLE);

    @(posedge clk);
    #1;
    check_state(IDLE);

    rst_n = 1'b1;
    @(posedge clk);
    #1;
    check_state(IDLE);

    start = 1'b1;
    @(posedge clk);
    #1;
    check_state(BUSY);

    start = 1'b0;
    @(posedge clk);
    #1;
    check_state(BUSY);

    rst_n = 1'b0;
    #1;
    check_state(IDLE);

    rst_n = 1'b1;
    @(posedge clk);
    #1;
    check_state(IDLE);

    start = 1'b1;
    @(posedge clk);
    #1;
    check_state(BUSY);

    start = 1'b0;
    done = 1'b1;
    @(posedge clk);
    #1;
    check_state(DONE);

    done = 1'b0;
    start = 1'b1;
    @(posedge clk);
    #1;
    check_state(IDLE);

    start = 1'b0;
    @(posedge clk);
    #1;
    check_state(IDLE);

    if (errors == 0)
      $display("TEST PASSED");
    else
      $display("TEST FAILED: %0d errors", errors);

    $finish;
  end
endmodule

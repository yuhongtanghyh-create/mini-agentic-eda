module tb_repair1_pulse_synchronizer;
  reg src_clk;
  reg src_rst_n;
  reg src_pulse;
  reg dst_clk;
  reg dst_rst_n;
  wire dst_pulse;

  reg exp_src_toggle;
  reg exp_sync_ff1;
  reg exp_sync_ff2;
  reg exp_sync_ff2_d;
  reg exp_dst_pulse;

  integer errors;
  integer got_pulses;
  integer exp_pulses;
  reg finished;

  repair1_pulse_synchronizer dut (
    .src_clk(src_clk),
    .src_rst_n(src_rst_n),
    .src_pulse(src_pulse),
    .dst_clk(dst_clk),
    .dst_rst_n(dst_rst_n),
    .dst_pulse(dst_pulse)
  );

  initial begin
    src_clk = 1'b0;
    forever #5 src_clk = ~src_clk;
  end

  initial begin
    dst_clk = 1'b0;
    forever #7 dst_clk = ~dst_clk;
  end

  task send_src_pulse;
  begin
    @(negedge src_clk);
    src_pulse = 1'b1;
    @(negedge src_clk);
    src_pulse = 1'b0;
  end
  endtask

  always @(posedge src_clk or negedge src_rst_n) begin
    if (!src_rst_n)
      exp_src_toggle <= 1'b0;
    else if (src_pulse)
      exp_src_toggle <= ~exp_src_toggle;
  end

  always @(posedge dst_clk or negedge dst_rst_n) begin
    if (!dst_rst_n) begin
      exp_sync_ff1   <= 1'b0;
      exp_sync_ff2   <= 1'b0;
      exp_sync_ff2_d <= 1'b0;
      exp_dst_pulse  <= 1'b0;
    end else begin
      exp_sync_ff1   <= exp_src_toggle;
      exp_sync_ff2   <= exp_sync_ff1;
      exp_sync_ff2_d <= exp_sync_ff2;
      exp_dst_pulse  <= exp_sync_ff2 ^ exp_sync_ff2_d;
    end
  end

  always @(posedge dst_clk) begin
    #1;
    if (dst_pulse !== exp_dst_pulse) begin
      errors = errors + 1;
      $display("FAIL time=%0t dst_pulse mismatch got=%0b expected=%0b", $time, dst_pulse, exp_dst_pulse);
    end
    if (dst_pulse === 1'b1)
      got_pulses = got_pulses + 1;
    if (exp_dst_pulse === 1'b1)
      exp_pulses = exp_pulses + 1;
  end

  initial begin
    errors = 0;
    got_pulses = 0;
    exp_pulses = 0;
    finished = 1'b0;
    src_pulse = 1'b0;
    src_rst_n = 1'b1;
    dst_rst_n = 1'b1;

    #1;
    src_rst_n = 1'b0;
    dst_rst_n = 1'b0;

    repeat (3) @(negedge src_clk);
    src_rst_n = 1'b1;
    repeat (2) @(negedge dst_clk);
    dst_rst_n = 1'b1;

    repeat (3) @(posedge src_clk);
    send_src_pulse();
    repeat (6) @(posedge src_clk);
    send_src_pulse();
    repeat (8) @(posedge src_clk);
    send_src_pulse();
    repeat (10) @(posedge src_clk);
    send_src_pulse();

    repeat (12) @(posedge src_clk);
    @(negedge src_clk);
    src_rst_n = 1'b0;
    src_pulse = 1'b0;
    @(negedge dst_clk);
    dst_rst_n = 1'b0;

    repeat (2) @(negedge src_clk);
    src_rst_n = 1'b1;
    repeat (2) @(negedge dst_clk);
    dst_rst_n = 1'b1;

    repeat (4) @(posedge src_clk);
    send_src_pulse();
    repeat (9) @(posedge src_clk);
    send_src_pulse();

    repeat (20) @(posedge dst_clk);

    if (got_pulses !== exp_pulses) begin
      errors = errors + 1;
      $display("FAIL pulse_count mismatch got=%0d expected=%0d", got_pulses, exp_pulses);
    end

    finished = 1'b1;
    if (errors == 0)
      $display("TEST PASSED");
    else
      $display("TEST FAILED: %0d errors", errors);
    $finish;
  end

  initial begin
    #5000;
    if (!finished) begin
      errors = errors + 1;
      $display("FAIL timeout");
      $display("TEST FAILED: %0d errors", errors);
      $finish;
    end
  end
endmodule

module short_onehot_fsm(clk, rst_n, start, done, state);
  input clk;
  input rst_n;
  input start;
  input done;
  output [2:0] state;
  reg [2:0] state;
  reg [2:0] next_state;

  localparam [2:0] IDLE = 3'b001;
  localparam [2:0] BUSY = 3'b010;
  localparam [2:0] DONE = 3'b100;

  always @(*) begin
    next_state = state;
    case (state)
      IDLE: begin
        if (start)
          next_state = BUSY;
        else
          next_state = IDLE;
      end
      BUSY: begin
        if (done)
          next_state = DONE;
        else
          next_state = BUSY;
      end
      DONE: begin
        next_state = IDLE;
      end
      default: begin
        next_state = IDLE;
      end
    endcase
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      state <= IDLE;
    else
      state <= next_state;
  end
endmodule

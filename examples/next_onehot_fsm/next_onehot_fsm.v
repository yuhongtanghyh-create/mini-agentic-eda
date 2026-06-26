module next_onehot_fsm (
    input clk,
    input rst_n,
    input start,
    input done,
    output reg [2:0] state
);

localparam IDLE = 3'b001;
localparam BUSY = 3'b010;
localparam DONE = 3'b100;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= IDLE;
    end else begin
        case (state)
            IDLE: begin
                if (start)
                    state <= BUSY;
                else
                    state <= IDLE;
            end
            BUSY: begin
                if (done)
                    state <= DONE;
                else
                    state <= BUSY;
            end
            DONE: begin
                state <= IDLE;
            end
            default: begin
                state <= IDLE;
            end
        endcase
    end
end

endmodule

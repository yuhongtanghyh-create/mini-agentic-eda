// 简化红绿灯 FSM:  RED -> GREEN -> YELLOW -> RED ...
// 每个状态停 N 个时钟（用一个 tick 计数器决定切换时机；这里简化成停 3 拍）
module traffic_fsm (
    input  wire       clk,
    input  wire       rst_n,
    output reg  [2:0] light   // {R, Y, G}: 100=red, 010=yellow, 001=green
);
    localparam RED    = 2'd0,
               GREEN  = 2'd1,
               YELLOW = 2'd2;

    reg [1:0] state, next_state;
    reg [1:0] cnt;

    // 状态寄存器
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= RED;
            cnt   <= 2'd0;
        end else begin
            if (cnt == 2'd2) begin
                state <= next_state;
                cnt   <= 2'd0;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end

    // 次态逻辑
    always @(*) begin
        case (state)
            RED:    next_state = GREEN;
            GREEN:  next_state = YELLOW;
            YELLOW: next_state = RED;
            default:next_state = RED;
        endcase
    end

    // 输出逻辑（Moore 型，输出只看当前状态）
    always @(*) begin
        case (state)
            RED:    light = 3'b100;
            GREEN:  light = 3'b001;
            YELLOW: light = 3'b010;
            default:light = 3'b100;
        endcase
    end
endmodule

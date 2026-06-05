// 8-bit ALU. op[2:0]:  0:add 1:sub 2:and 3:or 4:xor 5:shl 6:shr 7:nor
module alu (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire [2:0] op,
    output reg  [7:0] y,
    output wire       zero
);
    always @(*) begin
        case (op)
            3'd0: y = a + b;
            3'd1: y = a - b;
            3'd2: y = a & b;
            3'd3: y = a | b;
            3'd4: y = a ^ b;
            3'd5: y = a << b[2:0];
            3'd6: y = a >> b[2:0];
            3'd7: y = ~(a | b);
            default: y = 8'h00;
        endcase
    end
    assign zero = (y == 8'h00);
endmodule

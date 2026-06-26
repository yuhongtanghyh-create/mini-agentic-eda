module short_priority_encoder4(
    input [3:0] req,
    output reg [1:0] idx,
    output reg valid
);

always @* begin
    valid = 1'b1;
    if (req[3]) begin
        idx = 2'b11;
    end else if (req[2]) begin
        idx = 2'b10;
    end else if (req[1]) begin
        idx = 2'b01;
    end else if (req[0]) begin
        idx = 2'b00;
    end else begin
        idx = 2'b00;
        valid = 1'b0;
    end
end

endmodule

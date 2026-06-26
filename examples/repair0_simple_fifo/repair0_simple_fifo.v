module repair0_simple_fifo_broken(
    clk,
    rst_n,
    wr_en,
    rd_en,
    din,
    dout,
    full,
    empty
);
    input clk;
    input rst_n;
    input wr_en;
    input rd_en;
    input [7:0] din;
    output [7:0] dout;
    output full;
    output empty;

    reg [7:0] dout;
    reg [7:0] mem [0:3];
    reg [1:0] wr_ptr;
    reg [1:0] rd_ptr;
    reg [2:0] count;

    assign full = (count == 3'd4);
    assign empty = (count == 3'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 2'd0;
            rd_ptr <= 2'd0;
            count <= 3'd0;
            dout <= 8'd0;
        end else begin
            case ({wr_en && !full, rd_en && !empty})
                2'b10: begin
                    mem[wr_ptr] <= din;
                    wr_ptr <= wr_ptr + 2'd1;
                    count <= count + 3'd1;
                end
                2'b01: begin
                    dout <= mem[rd_ptr];
                    rd_ptr <= rd_ptr + 2'd1;
                    count <= count - 3'd1;
                end
                2'b11: begin
                    mem[wr_ptr] <= din;
                    wr_ptr <= wr_ptr + 2'd1;
                    dout <= mem[rd_ptr];
                    rd_ptr <= rd_ptr + 2'd1;
                end
                default: begin
                end
            endcase
        end
    end
endmodule

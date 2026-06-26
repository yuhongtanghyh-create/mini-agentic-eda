module sonnet_simple_fifo(
    input clk,
    input rst_n,
    input wr_en,
    input rd_en,
    input [7:0] din,
    output reg [7:0] dout,
    output full,
    output empty
);
    reg [7:0] mem [0:3];
    reg [1:0] wr_ptr;
    reg [1:0] rd_ptr;
    reg [2:0] count;
    wire do_write;
    wire do_read;

    assign full = (count == 3'd4);
    assign empty = (count == 3'd0);
    assign do_write = wr_en && !full;
    assign do_read = rd_en && !empty;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 2'd0;
            rd_ptr <= 2'd0;
            count <= 3'd0;
            dout <= 8'd0;
        end else begin
            if (do_read) begin
                dout <= mem[rd_ptr];
                rd_ptr <= rd_ptr + 2'd1;
            end
            if (do_write) begin
                mem[wr_ptr] <= din;
                wr_ptr <= wr_ptr + 2'd1;
            end
            case ({do_write, do_read})
                2'b10: count <= count + 3'd1;
                2'b01: count <= count - 3'd1;
                default: count <= count;
            endcase
        end
    end
endmodule

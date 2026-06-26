module next_simple_fifo (
    input clk,
    input rst_n,
    input wr_en,
    input rd_en,
    input [7:0] din,
    output reg [7:0] dout,
    output reg full,
    output reg empty
);
    reg [7:0] mem [0:3];
    reg [1:0] wr_ptr;
    reg [1:0] rd_ptr;
    reg [2:0] count;
    reg [2:0] next_count;

    wire do_wr;
    wire do_rd;

    assign do_wr = wr_en && !full;
    assign do_rd = rd_en && !empty;

    always @* begin
        next_count = count;
        if (do_wr && !do_rd) begin
            next_count = count + 3'd1;
        end else if (!do_wr && do_rd) begin
            next_count = count - 3'd1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 2'd0;
            rd_ptr <= 2'd0;
            count <= 3'd0;
            dout <= 8'd0;
            full <= 1'b0;
            empty <= 1'b1;
        end else begin
            if (do_wr) begin
                mem[wr_ptr] <= din;
                wr_ptr <= wr_ptr + 2'd1;
            end
            if (do_rd) begin
                dout <= mem[rd_ptr];
                rd_ptr <= rd_ptr + 2'd1;
            end
            count <= next_count;
            full <= (next_count == 3'd4);
            empty <= (next_count == 3'd0);
        end
    end
endmodule

module tb_short_simple_fifo;
reg clk;
reg rst_n;
reg wr_en;
reg rd_en;
reg [7:0] din;
wire [7:0] dout;
wire full;
wire empty;

reg [7:0] model_mem [0:3];
reg [1:0] model_wptr;
reg [1:0] model_rptr;
integer model_count;
integer errors;

short_simple_fifo dut (
    .clk(clk),
    .rst_n(rst_n),
    .wr_en(wr_en),
    .rd_en(rd_en),
    .din(din),
    .dout(dout),
    .full(full),
    .empty(empty)
);

always #5 clk = ~clk;

task do_step;
    input wr;
    input rd;
    input [7:0] data;
    reg old_full;
    reg old_empty;
    reg do_write_local;
    reg do_read_local;
    reg [7:0] expected_read;
    reg expected_full;
    reg expected_empty;
    begin
        old_full = (model_count == 4);
        old_empty = (model_count == 0);
        do_write_local = wr && !old_full;
        do_read_local = rd && !old_empty;

        if (do_read_local)
            expected_read = model_mem[model_rptr];

        @(negedge clk);
        wr_en = wr;
        rd_en = rd;
        din = data;

        @(posedge clk);
        #1;

        if (do_read_local && (dout !== expected_read)) begin
            errors = errors + 1;
            $display("FAIL: read mismatch got=%02x expected=%02x", dout, expected_read);
        end

        if (do_write_local) begin
            model_mem[model_wptr] = data;
            model_wptr = model_wptr + 1;
        end

        if (do_read_local) begin
            model_rptr = model_rptr + 1;
        end

        case ({do_write_local, do_read_local})
            2'b10: model_count = model_count + 1;
            2'b01: model_count = model_count - 1;
            default: model_count = model_count;
        endcase

        expected_full = (model_count == 4) ? 1'b1 : 1'b0;
        expected_empty = (model_count == 0) ? 1'b1 : 1'b0;

        if (full !== expected_full) begin
            errors = errors + 1;
            $display("FAIL: full mismatch got=%0d expected=%0d", full, expected_full);
        end

        if (empty !== expected_empty) begin
            errors = errors + 1;
            $display("FAIL: empty mismatch got=%0d expected=%0d", empty, expected_empty);
        end
    end
endtask

initial begin
    clk = 1'b0;
    rst_n = 1'b0;
    wr_en = 1'b0;
    rd_en = 1'b0;
    din = 8'h00;
    model_wptr = 2'd0;
    model_rptr = 2'd0;
    model_count = 0;
    errors = 0;

    @(posedge clk);
    @(posedge clk);
    #1;

    if (empty !== 1'b1) begin
        errors = errors + 1;
        $display("FAIL: reset empty mismatch got=%0d expected=%0d", empty, 1'b1);
    end
    if (full !== 1'b0) begin
        errors = errors + 1;
        $display("FAIL: reset full mismatch got=%0d expected=%0d", full, 1'b0);
    end
    if (dout !== 8'h00) begin
        errors = errors + 1;
        $display("FAIL: reset dout mismatch got=%02x expected=%02x", dout, 8'h00);
    end

    rst_n = 1'b1;

    do_step(1'b1, 1'b0, 8'h11);
    do_step(1'b1, 1'b0, 8'h22);
    do_step(1'b1, 1'b0, 8'h33);
    do_step(1'b1, 1'b0, 8'h44);
    do_step(1'b1, 1'b0, 8'h99);
    do_step(1'b0, 1'b1, 8'h00);
    do_step(1'b1, 1'b1, 8'h55);
    do_step(1'b0, 1'b1, 8'h00);
    do_step(1'b0, 1'b1, 8'h00);
    do_step(1'b0, 1'b1, 8'h00);
    do_step(1'b0, 1'b1, 8'h00);

    @(negedge clk);
    wr_en = 1'b0;
    rd_en = 1'b0;
    din = 8'h00;
    @(posedge clk);
    #1;

    if (errors == 0)
        $display("TEST PASSED");
    else
        $display("TEST FAILED: %0d errors", errors);

    $finish;
end

endmodule

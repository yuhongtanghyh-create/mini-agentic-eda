module tb_repair1_simple_fifo;
reg clk;
reg rst_n;
reg wr_en;
reg rd_en;
reg [7:0] din;
wire [7:0] dout;
wire full;
wire empty;

repair1_simple_fifo dut (
    .clk(clk),
    .rst_n(rst_n),
    .wr_en(wr_en),
    .rd_en(rd_en),
    .din(din),
    .dout(dout),
    .full(full),
    .empty(empty)
);

integer errors;
reg [7:0] model_mem [0:3];
integer model_rp;
integer model_wp;
integer model_count;
reg [7:0] model_dout;

always #5 clk = ~clk;

task reset_model;
begin
    model_rp = 0;
    model_wp = 0;
    model_count = 0;
    model_dout = 8'h00;
end
endtask

task check_outputs;
reg exp_full;
reg exp_empty;
begin
    exp_full = (model_count == 4);
    exp_empty = (model_count == 0);

    if (dout !== model_dout) begin
        $display("FAIL dout got=%02x expected=%02x", dout, model_dout);
        errors = errors + 1;
    end
    if (full !== exp_full) begin
        $display("FAIL full got=%b expected=%b", full, exp_full);
        errors = errors + 1;
    end
    if (empty !== exp_empty) begin
        $display("FAIL empty got=%b expected=%b", empty, exp_empty);
        errors = errors + 1;
    end
end
endtask

task cycle;
input wr;
input rd;
input [7:0] data;
integer valid_w;
integer valid_r;
reg [7:0] read_val;
begin
    @(negedge clk);
    wr_en = wr;
    rd_en = rd;
    din = data;

    valid_w = wr && (model_count < 4);
    valid_r = rd && (model_count > 0);
    read_val = model_dout;
    if (valid_r)
        read_val = model_mem[model_rp];

    @(posedge clk);
    #1;

    if (valid_w) begin
        model_mem[model_wp] = data;
        if (model_wp == 3)
            model_wp = 0;
        else
            model_wp = model_wp + 1;
    end

    if (valid_r) begin
        model_dout = read_val;
        if (model_rp == 3)
            model_rp = 0;
        else
            model_rp = model_rp + 1;
    end

    if (valid_w && !valid_r)
        model_count = model_count + 1;
    else if (!valid_w && valid_r)
        model_count = model_count - 1;

    check_outputs();
end
endtask

task async_reset;
begin
    @(negedge clk);
    wr_en = 0;
    rd_en = 0;
    din = 8'h00;
    rst_n = 0;
    #1;
    reset_model();
    check_outputs();

    @(negedge clk);
    rst_n = 1;
    #1;
    check_outputs();
end
endtask

initial begin
    errors = 0;
    clk = 0;
    rst_n = 1;
    wr_en = 0;
    rd_en = 0;
    din = 8'h00;
    reset_model();

    #1;
    rst_n = 0;
    #1;
    check_outputs();

    @(negedge clk);
    rst_n = 1;
    #1;
    check_outputs();

    cycle(1, 0, 8'h11);
    cycle(1, 0, 8'h22);
    cycle(1, 0, 8'h33);
    cycle(1, 0, 8'h44);
    cycle(1, 0, 8'h55);

    cycle(0, 1, 8'h00);
    cycle(1, 1, 8'h66);
    cycle(0, 1, 8'h00);
    cycle(0, 1, 8'h00);
    cycle(0, 1, 8'h00);
    cycle(0, 1, 8'h00);

    cycle(1, 1, 8'h77);
    cycle(0, 1, 8'h00);

    cycle(1, 0, 8'h88);
    async_reset();

    cycle(1, 0, 8'h99);
    cycle(0, 1, 8'h00);

    @(negedge clk);
    wr_en = 0;
    rd_en = 0;
    din = 8'h00;
    #1;
    check_outputs();

    if (errors == 0)
        $display("TEST PASSED");
    else
        $display("TEST FAILED: %0d errors", errors);

    $finish;
end

endmodule

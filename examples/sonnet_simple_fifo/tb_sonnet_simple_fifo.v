`timescale 1ns/1ps

module tb_sonnet_simple_fifo;
    reg clk;
    reg rst_n;
    reg wr_en;
    reg rd_en;
    reg [7:0] din;
    wire [7:0] dout;
    wire full;
    wire empty;

    integer errors;
    reg [7:0] model_mem [0:3];
    reg [1:0] model_rptr;
    reg [1:0] model_wptr;
    integer model_count;
    reg [7:0] model_dout;

    sonnet_simple_fifo dut (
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

    task reset_model;
    begin
        model_rptr = 2'd0;
        model_wptr = 2'd0;
        model_count = 0;
        model_dout = 8'h00;
    end
    endtask

    task check_outputs;
        input [31:0] step_id;
        input [7:0] exp_dout;
        input exp_full;
        input exp_empty;
    begin
        if (dout !== exp_dout) begin
            errors = errors + 1;
            $display("FAIL step %0d dout got=%0h expected=%0h", step_id, dout, exp_dout);
        end
        if (full !== exp_full) begin
            errors = errors + 1;
            $display("FAIL step %0d full got=%0d expected=%0d", step_id, full, exp_full);
        end
        if (empty !== exp_empty) begin
            errors = errors + 1;
            $display("FAIL step %0d empty got=%0d expected=%0d", step_id, empty, exp_empty);
        end
    end
    endtask

    task do_cycle;
        input cycle_wr;
        input cycle_rd;
        input [7:0] cycle_din;
        input [31:0] step_id;
        integer valid_wr;
        integer valid_rd;
        integer next_count;
        reg [7:0] exp_dout;
        reg exp_full;
        reg exp_empty;
    begin
        @(negedge clk);
        wr_en = cycle_wr;
        rd_en = cycle_rd;
        din = cycle_din;

        valid_wr = cycle_wr && (model_count < 4);
        valid_rd = cycle_rd && (model_count > 0);
        exp_dout = model_dout;
        if (valid_rd)
            exp_dout = model_mem[model_rptr];
        next_count = model_count + valid_wr - valid_rd;
        exp_full = (next_count == 4);
        exp_empty = (next_count == 0);

        @(posedge clk);
        #1;
        check_outputs(step_id, exp_dout, exp_full, exp_empty);

        if (valid_rd) begin
            model_dout = model_mem[model_rptr];
            model_rptr = model_rptr + 2'd1;
        end
        if (valid_wr) begin
            model_mem[model_wptr] = cycle_din;
            model_wptr = model_wptr + 2'd1;
        end
        model_count = next_count;
    end
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b1;
        wr_en = 1'b0;
        rd_en = 1'b0;
        din = 8'h00;
        errors = 0;
        reset_model();

        #1;
        rst_n = 1'b0;
        #1;
        check_outputs(0, 8'h00, 1'b0, 1'b1);

        #6;
        rst_n = 1'b1;
        #1;
        check_outputs(0, 8'h00, 1'b0, 1'b1);

        do_cycle(1'b1, 1'b0, 8'h11, 1);
        do_cycle(1'b1, 1'b0, 8'h22, 2);
        do_cycle(1'b1, 1'b0, 8'h33, 3);
        do_cycle(1'b1, 1'b0, 8'h44, 4);
        do_cycle(1'b1, 1'b0, 8'h55, 5);
        do_cycle(1'b0, 1'b1, 8'h00, 6);
        do_cycle(1'b0, 1'b1, 8'h00, 7);
        do_cycle(1'b1, 1'b1, 8'h55, 8);
        do_cycle(1'b1, 1'b1, 8'h66, 9);
        do_cycle(1'b0, 1'b1, 8'h00, 10);
        do_cycle(1'b0, 1'b1, 8'h00, 11);
        do_cycle(1'b0, 1'b1, 8'h00, 12);
        do_cycle(1'b1, 1'b1, 8'h77, 13);
        do_cycle(1'b0, 1'b1, 8'h00, 14);
        do_cycle(1'b1, 1'b0, 8'hA1, 15);
        do_cycle(1'b1, 1'b0, 8'hA2, 16);
        do_cycle(1'b1, 1'b0, 8'hA3, 17);
        do_cycle(1'b1, 1'b0, 8'hA4, 18);
        do_cycle(1'b1, 1'b1, 8'hB0, 19);
        do_cycle(1'b0, 1'b1, 8'h00, 20);
        do_cycle(1'b0, 1'b1, 8'h00, 21);
        do_cycle(1'b0, 1'b1, 8'h00, 22);
        do_cycle(1'b0, 1'b0, 8'h00, 23);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

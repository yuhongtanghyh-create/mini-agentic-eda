`timescale 1ns/1ps
module tb_next_simple_fifo;
    reg clk;
    reg rst_n;
    reg wr_en;
    reg rd_en;
    reg [7:0] din;
    wire [7:0] dout;
    wire full;
    wire empty;

    next_simple_fifo dut (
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
    integer exp_count;
    reg [7:0] exp_mem [0:3];
    reg [1:0] exp_head;
    reg [1:0] exp_tail;
    reg [7:0] exp_dout;

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task check_outputs;
        input [255:0] label;
        begin
            if (dout !== exp_dout) begin
                $display("FAIL %0s dout got=%02h expected=%02h", label, dout, exp_dout);
                errors = errors + 1;
            end
            if (full !== (exp_count == 4)) begin
                $display("FAIL %0s full got=%0b expected=%0b", label, full, (exp_count == 4));
                errors = errors + 1;
            end
            if (empty !== (exp_count == 0)) begin
                $display("FAIL %0s empty got=%0b expected=%0b", label, empty, (exp_count == 0));
                errors = errors + 1;
            end
        end
    endtask

    task fifo_step;
        input w;
        input r;
        input [7:0] data;
        input [255:0] label;
        reg do_wr;
        reg do_rd;
        begin
            @(negedge clk);
            wr_en = w;
            rd_en = r;
            din = data;
            do_wr = w && (exp_count < 4);
            do_rd = r && (exp_count > 0);

            @(posedge clk);
            if (do_rd) begin
                exp_dout = exp_mem[exp_head];
                exp_head = exp_head + 2'd1;
            end
            if (do_wr) begin
                exp_mem[exp_tail] = data;
                exp_tail = exp_tail + 2'd1;
            end
            if (do_wr && !do_rd) begin
                exp_count = exp_count + 1;
            end else if (!do_wr && do_rd) begin
                exp_count = exp_count - 1;
            end
            #1;
            check_outputs(label);
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 1'b1;
        wr_en = 1'b0;
        rd_en = 1'b0;
        din = 8'h00;
        exp_count = 0;
        exp_head = 2'd0;
        exp_tail = 2'd0;
        exp_dout = 8'h00;
        exp_mem[0] = 8'h00;
        exp_mem[1] = 8'h00;
        exp_mem[2] = 8'h00;
        exp_mem[3] = 8'h00;

        #1;
        rst_n = 1'b0;
        #2;
        check_outputs("reset");
        @(negedge clk);
        rst_n = 1'b1;

        fifo_step(1'b0, 1'b1, 8'h00, "read while empty");
        fifo_step(1'b1, 1'b0, 8'ha5, "write A5");
        fifo_step(1'b0, 1'b1, 8'h00, "read A5");

        fifo_step(1'b1, 1'b0, 8'h11, "fill 11");
        fifo_step(1'b1, 1'b0, 8'h22, "fill 22");
        fifo_step(1'b1, 1'b0, 8'h33, "fill 33");
        fifo_step(1'b1, 1'b0, 8'h44, "fill 44");
        fifo_step(1'b1, 1'b0, 8'h99, "write ignored full");
        fifo_step(1'b0, 1'b1, 8'h00, "read 11 from full");
        fifo_step(1'b1, 1'b0, 8'h55, "write 55 after space");
        fifo_step(1'b0, 1'b1, 8'h00, "read 22");
        fifo_step(1'b0, 1'b1, 8'h00, "read 33");
        fifo_step(1'b0, 1'b1, 8'h00, "read 44");
        fifo_step(1'b0, 1'b1, 8'h00, "read 55");

        fifo_step(1'b1, 1'b1, 8'hdd, "sim write read while empty");
        fifo_step(1'b0, 1'b1, 8'h00, "read DD after empty sim");

        fifo_step(1'b1, 1'b0, 8'haa, "sim prep AA");
        fifo_step(1'b1, 1'b0, 8'hbb, "sim prep BB");
        fifo_step(1'b1, 1'b1, 8'hcc, "sim read AA write CC");
        fifo_step(1'b0, 1'b1, 8'h00, "read BB after sim");
        fifo_step(1'b0, 1'b1, 8'h00, "read CC after sim");

        fifo_step(1'b1, 1'b0, 8'h01, "full sim prep 01");
        fifo_step(1'b1, 1'b0, 8'h02, "full sim prep 02");
        fifo_step(1'b1, 1'b0, 8'h03, "full sim prep 03");
        fifo_step(1'b1, 1'b0, 8'h04, "full sim prep 04");
        fifo_step(1'b1, 1'b1, 8'h05, "sim read full write blocked");
        fifo_step(1'b0, 1'b1, 8'h00, "read 02 after full sim");
        fifo_step(1'b0, 1'b1, 8'h00, "read 03 after full sim");
        fifo_step(1'b0, 1'b1, 8'h00, "read 04 after full sim");

        @(negedge clk);
        wr_en = 1'b0;
        rd_en = 1'b0;
        din = 8'h00;

        if (errors == 0) begin
            $display("TEST PASSED");
        end else begin
            $display("TEST FAILED: %0d errors", errors);
        end
        $finish;
    end
endmodule

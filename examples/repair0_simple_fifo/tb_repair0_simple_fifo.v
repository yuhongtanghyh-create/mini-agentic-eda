module tb_repair0_simple_fifo;
    reg clk;
    reg rst_n;
    reg wr_en;
    reg rd_en;
    reg [7:0] din;
    wire [7:0] dout;
    wire full;
    wire empty;
    integer errors;

    repair0_simple_fifo dut (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .rd_en(rd_en),
        .din(din),
        .dout(dout),
        .full(full),
        .empty(empty)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task apply_cycle;
        input wr;
        input rd;
        input [7:0] data;
        begin
            @(negedge clk);
            wr_en = wr;
            rd_en = rd;
            din = data;
            @(posedge clk);
            #1;
        end
    endtask

    task check_bit;
        input [8*64:1] msg;
        input got;
        input expected;
        begin
            if (got !== expected) begin
                $display("FAIL %s got=%0d expected=%0d", msg, got, expected);
                errors = errors + 1;
            end
        end
    endtask

    task check_byte;
        input [8*64:1] msg;
        input [7:0] got;
        input [7:0] expected;
        begin
            if (got !== expected) begin
                $display("FAIL %s got=0x%0h expected=0x%0h", msg, got, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 1'b0;
        wr_en = 1'b0;
        rd_en = 1'b0;
        din = 8'h00;

        #1;
        check_bit("reset empty", empty, 1'b1);
        check_bit("reset full", full, 1'b0);
        check_byte("reset dout", dout, 8'h00);

        #12;
        rst_n = 1'b1;
        #1;
        check_bit("after release empty", empty, 1'b1);
        check_bit("after release full", full, 1'b0);
        check_byte("after release dout", dout, 8'h00);

        apply_cycle(1'b1, 1'b0, 8'h11);
        check_bit("after write11 empty", empty, 1'b0);
        check_bit("after write11 full", full, 1'b0);

        apply_cycle(1'b1, 1'b0, 8'h22);
        check_bit("after write22 empty", empty, 1'b0);
        check_bit("after write22 full", full, 1'b0);

        apply_cycle(1'b1, 1'b0, 8'h33);
        check_bit("after write33 empty", empty, 1'b0);
        check_bit("after write33 full", full, 1'b0);

        apply_cycle(1'b1, 1'b0, 8'h44);
        check_bit("after write44 empty", empty, 1'b0);
        check_bit("after write44 full", full, 1'b1);

        apply_cycle(1'b1, 1'b0, 8'h55);
        check_bit("after blocked write empty", empty, 1'b0);
        check_bit("after blocked write full", full, 1'b1);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value 1", dout, 8'h11);
        check_bit("after read1 empty", empty, 1'b0);
        check_bit("after read1 full", full, 1'b0);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value 2", dout, 8'h22);
        check_bit("after read2 empty", empty, 1'b0);
        check_bit("after read2 full", full, 1'b0);

        apply_cycle(1'b1, 1'b1, 8'h66);
        check_byte("simultaneous read/write dout", dout, 8'h33);
        check_bit("after sim rw empty", empty, 1'b0);
        check_bit("after sim rw full", full, 1'b0);

        apply_cycle(1'b1, 1'b0, 8'h77);
        check_bit("after write77 empty", empty, 1'b0);
        check_bit("after write77 full", full, 1'b0);

        apply_cycle(1'b1, 1'b0, 8'h88);
        check_bit("after write88 empty", empty, 1'b0);
        check_bit("after write88 full", full, 1'b1);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value 3", dout, 8'h44);
        check_bit("after read3 empty", empty, 1'b0);
        check_bit("after read3 full", full, 1'b0);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value 4", dout, 8'h66);
        check_bit("after read4 empty", empty, 1'b0);
        check_bit("after read4 full", full, 1'b0);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value 5", dout, 8'h77);
        check_bit("after read5 empty", empty, 1'b0);
        check_bit("after read5 full", full, 1'b0);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value 6", dout, 8'h88);
        check_bit("after read6 empty", empty, 1'b1);
        check_bit("after read6 full", full, 1'b0);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_bit("after blocked read empty", empty, 1'b1);
        check_bit("after blocked read full", full, 1'b0);

        @(negedge clk);
        wr_en = 1'b0;
        rd_en = 1'b0;
        din = 8'h00;
        rst_n = 1'b0;
        #1;
        check_bit("mid reset empty", empty, 1'b1);
        check_bit("mid reset full", full, 1'b0);
        check_byte("mid reset dout", dout, 8'h00);

        #7;
        rst_n = 1'b1;
        #1;
        check_bit("after mid reset empty", empty, 1'b1);
        check_bit("after mid reset full", full, 1'b0);
        check_byte("after mid reset dout", dout, 8'h00);

        apply_cycle(1'b1, 1'b0, 8'hA5);
        check_bit("after writeA5 empty", empty, 1'b0);
        check_bit("after writeA5 full", full, 1'b0);

        apply_cycle(1'b0, 1'b1, 8'h00);
        check_byte("read value A5", dout, 8'hA5);
        check_bit("after readA5 empty", empty, 1'b1);
        check_bit("after readA5 full", full, 1'b0);

        wr_en = 1'b0;
        rd_en = 1'b0;
        din = 8'h00;

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
endmodule

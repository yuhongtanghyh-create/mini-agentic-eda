`timescale 1ns/1ps
module tb_alu;
    reg  [7:0] a, b;
    reg  [2:0] op;
    wire [7:0] y;
    wire       zero;
    integer    errors = 0;

    alu dut(.a(a), .b(b), .op(op), .y(y), .zero(zero));

    task check(input [7:0] ea, input [7:0] eb, input [2:0] eop, input [7:0] expected);
        begin
            a = ea; b = eb; op = eop;
            #1;
            if (y !== expected) begin
                $display("FAIL op=%0d a=%0h b=%0h got=%0h exp=%0h",
                         eop, ea, eb, y, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        check(8'h12, 8'h34, 3'd0, 8'h46);          // add
        check(8'h50, 8'h10, 3'd1, 8'h40);          // sub
        check(8'hF0, 8'h0F, 3'd2, 8'h00);          // and
        check(8'hF0, 8'h0F, 3'd3, 8'hFF);          // or
        check(8'hAA, 8'h55, 3'd4, 8'hFF);          // xor
        check(8'h01, 8'h03, 3'd5, 8'h08);          // shl 3
        check(8'h80, 8'h02, 3'd6, 8'h20);          // shr 2
        check(8'hF0, 8'h0F, 3'd7, 8'h00);          // nor → ~(FF) = 0

        // 测 zero 标志
        a = 8'h00; b = 8'h00; op = 3'd0; #1;
        if (zero !== 1'b1) begin
            $display("FAIL: zero flag should be 1 when y==0");
            errors = errors + 1;
        end

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
endmodule

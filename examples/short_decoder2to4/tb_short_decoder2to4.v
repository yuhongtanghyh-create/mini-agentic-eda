module tb_short_decoder2to4;
    reg [1:0] a;
    reg en;
    wire [3:0] y;
    reg [3:0] expected;
    integer errors;

    short_decoder2to4 dut (
        .a(a),
        .en(en),
        .y(y)
    );

    task check;
    begin
        expected = en ? (4'b0001 << a) : 4'b0000;
        #1;
        if (y !== expected) begin
            errors = errors + 1;
            $display("FAIL a=%0d en=%0d got=%b expected=%b", a, en, y, expected);
        end
    end
    endtask

    initial begin
        errors = 0;

        en = 0; a = 0; check;
        en = 0; a = 1; check;
        en = 0; a = 2; check;
        en = 0; a = 3; check;

        en = 1; a = 0; check;
        en = 1; a = 1; check;
        en = 1; a = 2; check;
        en = 1; a = 3; check;

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

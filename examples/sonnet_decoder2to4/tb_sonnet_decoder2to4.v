module tb_sonnet_decoder2to4;
    reg [1:0] a;
    reg en;
    wire [3:0] y;
    reg [3:0] expected;
    integer errors;
    integer i;
    integer j;

    sonnet_decoder2to4 dut (
        .a(a),
        .en(en),
        .y(y)
    );

    task check_output;
        begin
            if (y !== expected) begin
                errors = errors + 1;
                $display("FAIL en=%0d a=%0d got=%b expected=%b", en, a, y, expected);
            end
        end
    endtask

    initial begin
        errors = 0;

        for (j = 0; j < 2; j = j + 1) begin
            en = j[0];
            for (i = 0; i < 4; i = i + 1) begin
                a = i[1:0];
                #1;
                if (en)
                    expected = (4'b0001 << a);
                else
                    expected = 4'b0000;
                check_output;
            end
        end

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

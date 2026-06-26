module tb_batch_parity4;
    reg [3:0] x;
    wire y;
    reg expected;
    integer i;
    integer errors;

    batch_parity4 dut (
        .x(x),
        .y(y)
    );

    initial begin
        errors = 0;
        for (i = 0; i < 16; i = i + 1) begin
            x = i;
            expected = x[0] ^ x[1] ^ x[2] ^ x[3];
            #1;
            if (y !== expected) begin
                $display("FAIL x=%b got=%b expected=%b", x, y, expected);
                errors = errors + 1;
            end
        end

        if (errors == 0) begin
            $display("TEST PASSED");
        end else begin
            $display("TEST FAILED: %0d errors", errors);
        end
        $finish;
    end
endmodule

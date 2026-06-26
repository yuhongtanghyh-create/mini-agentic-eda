module tb_next_mux4;
    reg [3:0] d;
    reg [1:0] sel;
    wire y;

    integer errors;
    integer di;
    integer si;
    reg expected;

    next_mux4 dut (
        .d(d),
        .sel(sel),
        .y(y)
    );

    initial begin
        errors = 0;

        for (di = 0; di < 16; di = di + 1) begin
            for (si = 0; si < 4; si = si + 1) begin
                d = di;
                sel = si;
                expected = (d >> sel) & 1'b1;
                #1;
                if (y !== expected) begin
                    $display("FAIL d=%b sel=%b got=%b expected=%b", d, sel, y, expected);
                    errors = errors + 1;
                end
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

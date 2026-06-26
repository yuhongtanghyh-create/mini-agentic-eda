module tb_repair0_mux4;
    reg [3:0] d;
    reg [1:0] sel;
    wire y;
    reg expected;
    integer errors;
    integer di;
    integer si;

    repair0_mux4 dut (
        .d(d),
        .sel(sel),
        .y(y)
    );

    initial begin
        errors = 0;
        d = 4'b0000;
        sel = 2'b00;

        for (di = 0; di < 16; di = di + 1) begin
            d = di[3:0];
            for (si = 0; si < 4; si = si + 1) begin
                sel = si[1:0];
                #1;
                expected = (di >> si) & 1;
                if (y !== expected) begin
                    errors = errors + 1;
                    $display("FAIL d=%b sel=%b got=%b expected=%b", d, sel, y, expected);
                end
            end
        end

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

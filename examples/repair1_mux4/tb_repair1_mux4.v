module tb_repair1_mux4;
    reg [3:0] d;
    reg [1:0] sel;
    wire y;
    integer i;
    integer j;
    integer errors;
    reg expected;

    repair1_mux4 dut (
        .d(d),
        .sel(sel),
        .y(y)
    );

    initial begin
        errors = 0;

        for (i = 0; i < 16; i = i + 1) begin
            d = i[3:0];
            for (j = 0; j < 4; j = j + 1) begin
                sel = j[1:0];
                #1;
                expected = d[sel];
                if (y !== expected) begin
                    errors = errors + 1;
                    $display("FAIL: d=%b sel=%b got=%b expected=%b", d, sel, y, expected);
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

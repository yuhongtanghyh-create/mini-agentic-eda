module tb_multiplier_4bit;

reg [3:0] a;
reg [3:0] b;
wire [7:0] product;

integer i;
integer j;
integer errors;
reg [7:0] expected;

multiplier_4bit dut (
    .a(a),
    .b(b),
    .product(product)
);

initial begin
    errors = 0;
    a = 0;
    b = 0;

    for (i = 0; i < 16; i = i + 1) begin
        for (j = 0; j < 16; j = j + 1) begin
            a = i[3:0];
            b = j[3:0];
            expected = i * j;
            #1;
            if (product !== expected) begin
                $display("FAIL a=%0d b=%0d got=%0d expected=%0d", a, b, product, expected);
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

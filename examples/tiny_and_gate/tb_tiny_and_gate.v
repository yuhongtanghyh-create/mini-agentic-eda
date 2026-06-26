module tb_tiny_and_gate;

reg a;
reg b;
wire y;
integer errors;

tiny_and_gate dut (
    .a(a),
    .b(b),
    .y(y)
);

task check;
    input ta;
    input tb;
    input expected;
    begin
        a = ta;
        b = tb;
        #1;
        if (y !== expected) begin
            errors = errors + 1;
            $display("FAIL: a=%b b=%b got=%b expected=%b", a, b, y, expected);
        end
    end
endtask

initial begin
    errors = 0;
    a = 0;
    b = 0;

    check(1'b0, 1'b0, 1'b0);
    check(1'b0, 1'b1, 1'b0);
    check(1'b1, 1'b0, 1'b0);
    check(1'b1, 1'b1, 1'b1);

    if (errors == 0) begin
        $display("TEST PASSED");
    end else begin
        $display("TEST FAILED: %0d errors", errors);
    end
    $finish;
end

endmodule

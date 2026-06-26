module tb_repair_loop_demo;
    reg a;
    reg b;
    wire y;
    integer errors;

    repair_loop_demo dut (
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
                $display("FAIL a=%b b=%b got=%b expected=%b", a, b, y, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        check(1'b0, 1'b0, 1'b0);
        check(1'b0, 1'b1, 1'b1);
        check(1'b1, 1'b0, 1'b1);
        check(1'b1, 1'b1, 1'b0);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);
        $finish;
    end
endmodule

module tb_short_priority_encoder4;
    reg [3:0] req;
    wire [1:0] idx;
    wire valid;
    integer errors;
    integer i;
    reg [1:0] exp_idx;
    reg exp_valid;

    short_priority_encoder4 dut (
        .req(req),
        .idx(idx),
        .valid(valid)
    );

    initial begin
        errors = 0;

        for (i = 0; i < 16; i = i + 1) begin
            req = i[3:0];
            #1;

            if (req[3]) begin
                exp_idx = 2'b11;
                exp_valid = 1'b1;
            end else if (req[2]) begin
                exp_idx = 2'b10;
                exp_valid = 1'b1;
            end else if (req[1]) begin
                exp_idx = 2'b01;
                exp_valid = 1'b1;
            end else if (req[0]) begin
                exp_idx = 2'b00;
                exp_valid = 1'b1;
            end else begin
                exp_idx = 2'b00;
                exp_valid = 1'b0;
            end

            if ((idx !== exp_idx) || (valid !== exp_valid)) begin
                errors = errors + 1;
                $display("FAIL req=%b got_idx=%b expected_idx=%b got_valid=%b expected_valid=%b", req, idx, exp_idx, valid, exp_valid);
            end
        end

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

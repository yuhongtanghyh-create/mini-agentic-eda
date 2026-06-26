module tb_sonnet_priority_encoder4;
    reg [3:0] req;
    wire [1:0] idx;
    wire valid;
    reg [1:0] exp_idx;
    reg exp_valid;
    integer i;
    integer errors;

    sonnet_priority_encoder4 dut (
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
                exp_valid = 1'b1;
                exp_idx = 2'b11;
            end else if (req[2]) begin
                exp_valid = 1'b1;
                exp_idx = 2'b10;
            end else if (req[1]) begin
                exp_valid = 1'b1;
                exp_idx = 2'b01;
            end else if (req[0]) begin
                exp_valid = 1'b1;
                exp_idx = 2'b00;
            end else begin
                exp_valid = 1'b0;
                exp_idx = 2'b00;
            end

            if (valid !== exp_valid || idx !== exp_idx) begin
                errors = errors + 1;
                $display("FAIL req=%b got_valid=%b expected_valid=%b got_idx=%b expected_idx=%b", req, valid, exp_valid, idx, exp_idx);
            end
        end

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

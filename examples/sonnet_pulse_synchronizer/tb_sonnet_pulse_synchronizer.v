`timescale 1ns/1ps
module tb_sonnet_pulse_synchronizer;
    reg src_clk;
    reg src_rst_n;
    reg src_pulse;
    reg dst_clk;
    reg dst_rst_n;
    wire dst_pulse;

    integer errors;
    integer expected_count;
    integer actual_count;
    reg prev_dst_pulse;

    sonnet_pulse_synchronizer dut (
        .src_clk(src_clk),
        .src_rst_n(src_rst_n),
        .src_pulse(src_pulse),
        .dst_clk(dst_clk),
        .dst_rst_n(dst_rst_n),
        .dst_pulse(dst_pulse)
    );

    initial begin
        src_clk = 1'b0;
        forever #5 src_clk = ~src_clk;
    end

    initial begin
        dst_clk = 1'b0;
        forever #7 dst_clk = ~dst_clk;
    end

    always @(posedge dst_clk) begin
        #1;
        if (!dst_rst_n) begin
            if (dst_pulse !== 1'b0) begin
                errors = errors + 1;
                $display("FAIL: dst_pulse during reset got=%b expected=0", dst_pulse);
            end
            prev_dst_pulse = 1'b0;
        end else begin
            if (dst_pulse === 1'b1) begin
                actual_count = actual_count + 1;
                if (actual_count > expected_count) begin
                    errors = errors + 1;
                    $display("FAIL: unexpected extra dst_pulse got=%0d expected=%0d", actual_count, expected_count);
                end
            end else if (dst_pulse !== 1'b0) begin
                errors = errors + 1;
                $display("FAIL: dst_pulse unknown got=%b expected=0/1", dst_pulse);
            end

            if ((prev_dst_pulse === 1'b1) && (dst_pulse === 1'b1)) begin
                errors = errors + 1;
                $display("FAIL: dst_pulse wider than one dst_clk cycle got=2 expected=1");
            end

            prev_dst_pulse = dst_pulse;
        end
    end

    task wait_dst_cycles;
        input integer count;
        integer i;
        begin
            for (i = 0; i < count; i = i + 1) begin
                @(posedge dst_clk);
                #2;
            end
        end
    endtask

    task wait_src_cycles;
        input integer count;
        integer i;
        begin
            for (i = 0; i < count; i = i + 1) begin
                @(posedge src_clk);
            end
        end
    endtask

    task send_src_pulse;
        begin
            @(negedge src_clk);
            src_pulse = 1'b1;
            expected_count = expected_count + 1;
            @(negedge src_clk);
            src_pulse = 1'b0;
        end
    endtask

    task wait_for_count;
        input integer target;
        integer cycles;
        begin
            cycles = 0;
            while ((actual_count < target) && (cycles < 40)) begin
                @(posedge dst_clk);
                #2;
                cycles = cycles + 1;
            end
            if (actual_count < target) begin
                errors = errors + 1;
                $display("FAIL: timeout waiting for dst_pulse count got=%0d expected=%0d", actual_count, target);
            end
        end
    endtask

    initial begin
        src_rst_n = 1'b0;
        dst_rst_n = 1'b0;
        src_pulse = 1'b0;
        errors = 0;
        expected_count = 0;
        actual_count = 0;
        prev_dst_pulse = 1'b0;

        #13;
        src_rst_n = 1'b1;
        #9;
        dst_rst_n = 1'b1;

        wait_dst_cycles(3);
        if (actual_count != 0) begin
            errors = errors + 1;
            $display("FAIL: unexpected pulse count after reset got=%0d expected=0", actual_count);
        end

        send_src_pulse();
        wait_for_count(1);
        wait_dst_cycles(3);

        wait_src_cycles(2);
        send_src_pulse();
        wait_for_count(2);
        wait_dst_cycles(4);

        wait_src_cycles(5);
        send_src_pulse();
        wait_for_count(3);
        wait_dst_cycles(5);

        wait_src_cycles(3);
        send_src_pulse();
        wait_for_count(4);
        wait_dst_cycles(6);

        if (actual_count != expected_count) begin
            errors = errors + 1;
            $display("FAIL: final pulse count mismatch got=%0d expected=%0d", actual_count, expected_count);
        end

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);

        $finish;
    end
endmodule

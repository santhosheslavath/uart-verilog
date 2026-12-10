`timescale 1ns/1ps

module uart_tb;
    parameter CLKS_PER_BIT = 16;

    reg        clk      = 1'b0;
    reg        rst      = 1'b1;
    reg        tx_start = 1'b0;
    reg  [7:0] tx_data  = 8'd0;
    wire       line, tx_busy, tx_done, rx_valid;
    wire [7:0] rx_data;

    integer errors = 0;
    integer i;
    reg [7:0] test_bytes [0:7];

    always #5 clk = ~clk;  // 100 MHz clock

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst(rst), .tx_start(tx_start), .tx_data(tx_data),
        .tx(line), .tx_busy(tx_busy), .tx_done(tx_done)
    );

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst(rst), .rx(line),
        .rx_data(rx_data), .rx_valid(rx_valid)
    );

    task send_and_check(input [7:0] data);
        begin
            @(posedge clk);
            tx_data  <= data;
            tx_start <= 1'b1;
            @(posedge clk);
            tx_start <= 1'b0;

            @(posedge rx_valid);          // receiver finished a byte
            if (rx_data !== data) begin
                $display("FAIL: sent %h, received %h", data, rx_data);
                errors = errors + 1;
            end else
                $display("OK:   sent %h, received %h", data, rx_data);

            @(posedge tx_done);
        end
    endtask

    initial begin
        $dumpfile("sim/uart.vcd");
        $dumpvars(0, uart_tb);

        test_bytes[0] = 8'h55;  test_bytes[1] = 8'hAA;
        test_bytes[2] = 8'h00;  test_bytes[3] = 8'hFF;
        test_bytes[4] = 8'h3C;  test_bytes[5] = 8'hA5;
        test_bytes[6] = 8'h01;  test_bytes[7] = 8'h80;

        repeat (5) @(posedge clk);
        rst = 1'b0;
        repeat (5) @(posedge clk);

        for (i = 0; i < 8; i = i + 1)
            send_and_check(test_bytes[i]);

        if (errors == 0) $display("RESULT: PASS");
        else             $display("RESULT: FAIL (%0d errors)", errors);
        $finish;
    end

    initial begin                        // watchdog: stop if something hangs
        #2000000;
        $display("RESULT: FAIL (timeout)");
        $finish;
    end
endmodule
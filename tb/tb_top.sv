`timescale 1ns/1ps
module tb;
    logic clk = 0, b1 = 1, tx, utx, wire_in = 0;
    logic [5:0] led;
    always #18.5 clk = ~clk;
    always @(tx) wire_in <= #3 tx;          // the jumper
    top u(.clk, .btn1_n(b1), .btn2_n(1'b1), .rx_pin(wire_in), .tx_pin(tx), .uart_tx(utx), .led);
    integer i, c, fail = 0;
    logic [7:0] ch;
    string line = "";
    task status;
        line = "";
        @(negedge clk); u.sec = 27_000_000 - 3;       // skip the one second wait
        for (c = 0; c < 27; c++) begin
            @(negedge utx); repeat (117) @(posedge clk);
            for (i = 0; i < 8; i++) begin repeat (234) @(posedge clk); ch[i] = utx; end
            repeat (234) @(posedge clk);
            if (ch >= 32) line = {line, string'(ch)};
        end
        $display("uart: %s  led=%b", line, led);
    endtask
    initial begin
        repeat (20000) @(posedge clk); status();
        if (!u.comma_locked || !u.prbs_locked || u.errs != 0) fail++;
        b1 = 0; repeat (50000) @(posedge clk); b1 = 1; status();
        if (u.errs == 0) fail++;
        $display("top: %0d failures", fail); $finish;
    end
endmodule

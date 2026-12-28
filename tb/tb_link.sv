`timescale 1ns/1ns
module tb;
    logic clk = 0, rst_n = 0, valid = 0, k = 0, ready, tx, rxk, rxv, locked, ce, de;
    logic [7:0] data = 0, rxd;
    logic [9:0] dly = 0;
    logic noise = 0, scoring = 1;
    int off, fail = 0, got, sent, errseen;
    logic [7:0] dummy;
    logic [7:0] q [$];
    always #4 clk = ~clk;
    pcs_tx t(.ser_clk(clk), .rst_n, .tx_data(data), .tx_k(k), .tx_valid(valid), .tx_ready(ready), .serial_out(tx));
    always @(posedge clk) dly <= {dly[8:0], tx};
    wire line = (off == 0 ? tx : dly[off-1]) ^ noise;
    pcs_rx r(.ser_clk(clk), .rst_n, .serial_in(line), .rx_data(rxd), .rx_k(rxk),
             .rx_valid(rxv), .locked, .code_err(ce), .disp_err(de));
    task chk(input logic ok, input string m); if (!ok) begin fail++; $display("FAIL off=%0d %s", off, m); end endtask
    always @(negedge clk) begin
        if (scoring && rxv && !rxk) begin
            chk(q.size() != 0 && rxd == q[0], "data");
            if (q.size() != 0) dummy = q.pop_front();
            got++;
        end
        if (ce || de) errseen++;
    end
    task send(input int n);
        repeat (n) begin
            do @(negedge clk); while (!ready);
            data = $urandom; valid = 1; q.push_back(data);
            @(posedge clk); #1 valid = 0;
        end
    endtask
    initial begin
        for (off = 0; off < 10; off++) begin
            rst_n = 0; q.delete(); got = 0; errseen = 0; repeat (4) @(negedge clk); rst_n = 1;
            repeat (100) @(negedge clk); chk(locked, "lock");
            send(1000); repeat (50) @(negedge clk);
            chk(got == 1000 && errseen == 0, "count");
        end
        off = 0;
        // corruption: data is garbage here, so scoring is off
        scoring = 0;
        repeat (3000) begin @(negedge clk); noise = ($urandom % 4 == 0); q.delete(); end
        chk(errseen > 0, "errors flagged");
        noise = 0; repeat (2000) @(negedge clk); q.delete(); got = 0; errseen = 0;
        chk(locked, "relock"); scoring = 1; send(200); repeat (50) @(negedge clk); chk(got == 200, "after relock");
        $display("link: %0d failures", fail);
        $display("lock drops seen: %0d", drops); $finish;
    end
    // drop detector (noise run)
    int drops = 0; always @(negedge locked) drops++;
endmodule

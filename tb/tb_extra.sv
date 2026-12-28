// Guide tests that were missing: golden model, no false lock, FIFO churn, coverage.
`timescale 1ns/1ps
module tb;
    logic clk = 0, rc = 0, rst_n = 0;
    always #5 clk = ~clk;
    always #6.85 rc = ~rc;
    integer fail = 0, i, fd;

    logic gbit;
    prbs7_gen g(.clk, .rst_n, .en(1'b1), .load_seed(1'b0), .seed(7'h0), .bit_out(gbit), .state_out());

    // pure PRBS on the line must never give comma lock
    logic [7:0] rxd; logic rxk, rxv, rlock, ce, de;
    pcs_rx r(.ser_clk(clk), .rst_n, .serial_in(gbit), .rx_data(rxd), .rx_k(rxk),
             .rx_valid(rxv), .locked(rlock), .code_err(ce), .disp_err(de));
    integer false_lock = 0;
    always @(posedge clk) if (rlock) false_lock++;

    // coverage: every data byte sent from both running disparities
    logic [7:0] data = 0; logic ready, tx;
    pcs_tx t(.ser_clk(clk), .rst_n, .tx_data(data), .tx_k(1'b0), .tx_valid(1'b1),
             .tx_ready(ready), .serial_out(tx));
    logic seen [512];
    integer covered = 0;
    always @(posedge clk) if (rst_n && ready) begin
        if (seen[{t.rd, data}] !== 1'b1) begin seen[{t.rd, data}] = 1; covered++; end
        data <= $urandom;
    end

    // FIFO kept nearly empty / nearly full for 100,000 write clocks
    logic we = 0, re = 0, full, empty, took = 0;
    logic [8:0] wd = 0, rd;
    logic [8:0] q [$];
    async_fifo f(.wr_clk(clk), .wr_rst_n(rst_n), .wr_en(we), .wr_data(wd), .full,
                 .rd_clk(rc), .rd_rst_n(rst_n), .rd_en(re), .rd_data(rd), .empty);
    always @(posedge clk) if (rst_n && we && !full) q.push_back(wd);
    always @(posedge rc) begin
        took = rst_n && re && !empty;
        #1 if (took) begin
            if (q.size() == 0) begin fail++; if (fail < 5) $display("empty q t=%0t", $time); end
            else begin if (rd !== q[0]) begin fail++; if (fail < 5) $display("t=%0t rd=%h exp=%h n=%0d", $time, rd, q[0], q.size()); end q.delete(0); end
        end
    end
    always @(negedge clk) begin we = rst_n && ($urandom % 3 == 0); wd = $urandom; end
    always @(negedge rc)  re = $urandom % 2;

    // Gray pointers may change by one bit per step
    logic [4:0] pw = 0, pr = 0;
    always @(negedge clk) begin if (rst_n && ((pw ^ f.wg) & ((pw ^ f.wg) - 5'd1)) != 0) fail++; pw = f.wg; end
    always @(negedge rc)  begin if (rst_n && ((pr ^ f.rg) & ((pr ^ f.rg) - 5'd1)) != 0) fail++; pr = f.rg; end

    initial begin
        fd = $fopen("build/prbs_bits.txt", "w");
        repeat (3) @(negedge clk); rst_n = 1;
        for (i = 0; i < 254; i++) begin $fwrite(fd, "%b", gbit); @(negedge clk); end
        $fclose(fd);
        repeat (100000) @(negedge clk);
        if (false_lock != 0) begin fail++; $display("FAIL false lock"); end
        if (covered != 512) begin fail++; $display("FAIL coverage"); end
        $display("coverage: %0d/512 byte x disparity, false locks: %0d", covered, false_lock);
        $display("extra: %0d failures", fail);
        $finish;
    end
endmodule

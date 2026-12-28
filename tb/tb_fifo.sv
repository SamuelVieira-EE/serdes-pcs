`timescale 1ns/1ps
module tb;
    logic wc = 0, rc = 0, rst_n = 0, we = 0, re = 0, full, empty, took = 0;
    logic [8:0] wd = 0, rd;
    logic [8:0] q [$];
    int fail = 0, pushed = 0, popped = 0;
    always #5 wc = ~wc;
    always #6.85 rc = ~rc;
    async_fifo f(.wr_clk(wc), .wr_rst_n(rst_n), .wr_en(we), .wr_data(wd), .full,
                 .rd_clk(rc), .rd_rst_n(rst_n), .rd_en(re), .rd_data(rd), .empty);
    always @(posedge wc) if (we && !full) begin q.push_back(wd); pushed++; end
    always @(posedge rc) begin
        took = re && !empty;
        #1 if (took) begin
            if (q.size() == 0 || rd !== q.pop_front()) fail++;
            popped++;
        end
    end
    initial begin
        #30 rst_n = 1;
        repeat (20) begin @(negedge wc); we = 1; wd = $urandom; end
        @(negedge wc); we = 0;
        if (!full || pushed != 16) fail++;
        re = 1; repeat (40) @(negedge rc); re = 0;
        if (!empty || popped != 16) fail++;
        fork
            while (pushed < 10016) begin @(negedge wc); we = $urandom; wd = $urandom; end
            while (popped < 10016) begin @(negedge rc); re = $urandom; end
        join_any
        we = 0; re = 1; repeat (100) @(negedge rc);
        if (popped != pushed) fail++;
        $display("fifo: %0d failures, %0d pushed, %0d popped", fail, pushed, popped); $finish;
    end
endmodule

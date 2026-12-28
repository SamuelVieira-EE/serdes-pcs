module tb;
    logic clk = 0, rst_n = 0, out, locked, flip;
    logic [31:0] errs, bits;
    int period, total, c = 0, up = 0, ok;
    always #1 clk = ~clk;
    prbs7_gen g(.clk, .rst_n, .en(1'b1), .load_seed(1'b0), .seed(7'h0), .bit_out(out), .state_out());
    prbs7_check k(.clk, .rst_n, .en(1'b1), .bit_in(out ^ flip), .locked, .error_count(errs), .bit_count(bits));
    assign flip = period != 0 && c == period - 1;
    always @(posedge clk) if (rst_n) begin
        c <= (c >= period - 1) ? 0 : c + 1;
        up <= up + locked;
    end
    initial begin
        ok = $value$plusargs("P=%d", period); ok = $value$plusargs("N=%d", total);
        repeat (2) @(negedge clk); rst_n = 1;
        repeat (total) @(negedge clk);
        $display("%0d %0d %0d %f", period, bits, errs, (up * 1.0) / total); $finish;
    end
endmodule

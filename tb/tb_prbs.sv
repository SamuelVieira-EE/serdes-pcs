`timescale 1ns/1ns
module tb;
    logic clk = 0, rst_n = 0, load = 0, flip = 0, dead = 0, out, locked;
    logic [6:0] seed = 0, st;
    logic [31:0] errs, bits;
    logic h [254];
    int ones = 0, e0, fail = 0;
    always #5 clk = ~clk;
    prbs7_gen g(.clk, .rst_n, .en(1'b1), .load_seed(load), .seed, .bit_out(out), .state_out(st));
    prbs7_check c(.clk, .rst_n, .en(1'b1), .bit_in(dead ? 1'b0 : out ^ flip),
                  .locked, .error_count(errs), .bit_count(bits));
    task chk(input logic ok, input string m); if (!ok) begin fail++; $display("FAIL %s", m); end endtask
    task run(input int n); repeat (n) @(negedge clk); endtask
    initial begin
        run(2); rst_n = 1;
        for (int i = 0; i < 254; i++) begin h[i] = out; run(1); end
        for (int i = 0; i < 127; i++) begin ones += h[i]; chk(h[i] == h[i+127], "period"); end
        chk(ones == 64, "ones");
        $write("first 28 bits: "); for (int i = 0; i < 28; i++) $write("%b", h[i]); $display("");
        run(10000); chk(locked && errs == 0, "clean");
        e0 = errs; flip = 1; run(1); flip = 0; run(100);
        chk(locked, "lock kept"); $display("errors from 1 flip: %0d", errs - e0);
        dead = 1; run(200); chk(!locked, "drop on zeros");
        dead = 0; run(200); chk(locked, "relock");
        seed = 7'h2A; load = 1; run(1); load = 0; run(300); chk(locked, "new phase");
        seed = 0; load = 1; run(1); load = 0; chk(st == 7'h7F, "zero seed");
        $display("prbs: %0d failures", fail); $finish;
    end
endmodule

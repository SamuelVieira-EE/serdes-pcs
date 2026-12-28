module prbs7_gen (
    input  logic clk, rst_n, en, load_seed,
    input  logic [6:0] seed,
    output logic bit_out,
    output logic [6:0] state_out
);
    logic [6:0] s;
    assign bit_out = s[6];
    assign state_out = s;
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n)         s <= 7'h7F;
        else if (load_seed) s <= (seed == 0) ? 7'h7F : seed;
        else if (en)        s <= {s[5:0], s[6] ^ s[5]};
endmodule

// Self-synchronizing checker: 1 wire error -> 3 counted errors.
module prbs7_check (
    input  logic clk, rst_n, en, bit_in,
    output logic locked,
    output logic [31:0] error_count, bit_count
);
    logic [6:0] s;
    logic [2:0] n;      // bits loaded
    logic [5:0] good;   // consecutive good predictions before lock
    logic [5:0] wpos;   // position in 64-bit window
    logic [3:0] werr;   // errors in window
    logic miss;
    assign miss = bit_in != (s[6] ^ s[5]);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s <= 0; n <= 0; good <= 0; wpos <= 0; werr <= 0;
            locked <= 0; error_count <= 0; bit_count <= 0;
        end else if (en) begin
            s <= {s[5:0], bit_in};
            if (n != 7) n <= n + 1;
            else if (!locked) begin
                // s == 0 guard: a dead all-zero line predicts itself
                if (miss || s == 0) good <= 0;
                else if (good == 31) begin locked <= 1; wpos <= 0; werr <= 0; end
                else good <= good + 1;
            end else begin
                bit_count <= bit_count + 1;
                if (miss) error_count <= error_count + 1;
                wpos <= wpos + 1;
                if (s == 0 || (miss && werr == 8)) begin
                    locked <= 0; good <= 0; n <= 0;
                end else if (wpos == 63) werr <= 0;
                else if (miss) werr <= werr + 1;
            end
        end
    end
endmodule

// One serial clock; the byte rate is an enable pulse every 10 cycles.
module pcs_tx (
    input  logic ser_clk, rst_n,
    input  logic [7:0] tx_data,
    input  logic tx_k, tx_valid,
    output logic tx_ready,
    output logic serial_out
);
    `include "tables_8b10b.svh"
    function automatic logic [3:0] ones10(input logic [9:0] v);
        integer i;
        begin ones10 = 0; for (i = 0; i < 10; i = i + 1) ones10 = ones10 + v[i]; end
    endfunction
    logic [9:0] sr, code;
    logic [3:0] n;
    logic rd;
    assign tx_ready = (n == 9);
    assign code = tx_valid ? enc_f(tx_data, tx_k, rd) : enc_f(8'hBC, 1'b1, rd);
    assign serial_out = sr[9];
    always_ff @(posedge ser_clk or negedge rst_n)
        if (!rst_n) begin sr <= 0; n <= 9; rd <= 0; end
        else if (tx_ready) begin
            sr <= code; n <= 0;
            if (ones10(code) != 5) rd <= ~rd;
        end else begin sr <= sr << 1; n <= n + 1; end
endmodule

module pcs_rx (
    input  logic ser_clk, rst_n, serial_in,
    output logic [7:0] rx_data,
    output logic rx_k, rx_valid, locked, code_err, disp_err
);
    `include "tables_8b10b.svh"
    function automatic logic [3:0] ones10(input logic [9:0] v);
        integer i;
        begin ones10 = 0; for (i = 0; i < 10; i = i + 1) ones10 = ones10 + v[i]; end
    endfunction
    typedef enum logic [1:0] {HUNT, CHECK, LOCKED} state_t;
    state_t st;
    logic [9:0] w, nw;
    logic [3:0] n, werr;
    logic [1:0] commas;
    logic [5:0] wsym;
    logic rd, comma, bad_code, bad_disp;
    logic [10:0] d;
    assign nw = {w[8:0], serial_in};
    assign comma = (nw == 10'b0011111010) || (nw == 10'b1100000101);
    assign d = dec_f(nw);
    assign bad_code = !d[10] && !d[9];
    assign bad_disp = !bad_code && !(rd ? d[10] : d[9]);
    assign locked = (st == LOCKED);
    always_ff @(posedge ser_clk or negedge rst_n) begin
        if (!rst_n) begin
            st <= HUNT; w <= 0; n <= 0; commas <= 0; rd <= 0; wsym <= 0; werr <= 0;
            rx_valid <= 0; rx_data <= 0; rx_k <= 0; code_err <= 0; disp_err <= 0;
        end else begin
            w <= nw;
            rx_valid <= 0; code_err <= 0; disp_err <= 0;
            n <= (n == 9) ? 0 : n + 1;
            if (st == HUNT) begin
                if (comma) begin
                    st <= CHECK; n <= 0; commas <= 1;
                    rd <= (nw == 10'b0011111010);  // RD after this comma
                end
            end else if (n == 9) begin
                if (ones10(nw) > 5) rd <= 1;
                else if (ones10(nw) < 5) rd <= 0;
                if (st == CHECK) begin
                    if (bad_code || bad_disp) st <= HUNT;
                    else if (comma) begin
                        if (commas == 2) begin st <= LOCKED; wsym <= 0; werr <= 0; end
                        commas <= commas + 1;
                    end
                end else begin
                    rx_data <= d[7:0]; rx_k <= d[8];
                    rx_valid <= !bad_code;
                    code_err <= bad_code; disp_err <= bad_disp;
                    wsym <= wsym + 1;
                    if ((bad_code || bad_disp) && werr == 7) st <= HUNT;
                    else if (wsym == 63) werr <= 0;
                    else if (bad_code || bad_disp) werr <= werr + 1;
                end
            end
        end
    end
    // a comma-less stream in CHECK waits here until a bad symbol sends it back
endmodule

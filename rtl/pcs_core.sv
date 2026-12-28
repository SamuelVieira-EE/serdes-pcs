// PRBS7 -> 8b/10b -> serial line -> comma align -> decode -> PRBS check.
// ERR_COUNT counts errors AFTER decoding, so it is not 3x the line errors.
module pcs_core (
    input  logic clk, rst_n,
    input  logic enable, prbs_mode, loopback,
    input  logic [31:0] inject,
    input  logic serial_in,
    output logic serial_out,
    output logic comma_locked, prbs_locked,
    output logic [31:0] err_count, bit_count
);
    logic run_n, tx_ready, tx_line, line_in, flip;
    logic [31:0] icnt;
    assign run_n = rst_n && enable;   // disabling clears the link and counters

    // TX: collect 8 PRBS bits per byte, MSB first
    logic [7:0] tbyte;
    logic [3:0] tcnt;
    logic pbit, gen_en, full;
    logic [3:0] slot;
    assign full = (tcnt == 8);
    assign gen_en = prbs_mode && !full;
    prbs7_gen gen (.clk(clk), .rst_n(run_n), .en(gen_en), .load_seed(1'b0),
                   .seed(7'h0), .bit_out(pbit), .state_out());
    always_ff @(posedge clk or negedge run_n)
        if (!run_n) begin tbyte <= 0; tcnt <= 0; end
        else if (gen_en) begin tbyte <= {tbyte[6:0], pbit}; tcnt <= tcnt + 1; end
        else if (tx_ready && slot != 0 && full) tcnt <= 0;

    pcs_tx tx (.ser_clk(clk), .rst_n(rst_n), .tx_data(tbyte), .tx_k(1'b0),
               .tx_valid(enable && prbs_mode && send), .tx_ready(tx_ready),
               .serial_out(tx_line));

    // every 16th symbol is left idle, so TX sends a K28.5 the receiver can align to
    logic send;
    assign send = full && (slot != 0);
    always_ff @(posedge clk or negedge run_n)
        if (!run_n) slot <= 0;
        else if (tx_ready) slot <= slot + 1;

    // error injector on the line
    assign flip = (inject != 0) && (icnt == 0);
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n) icnt <= 0;
        else icnt <= (inject == 0 || icnt >= inject - 1) ? 32'd0 : icnt + 1;
    assign serial_out = tx_line ^ flip;
    assign line_in = loopback ? serial_out : serial_in;

    logic [7:0] rx_data;
    logic rx_k, rx_valid, code_err, disp_err;
    pcs_rx rx (.ser_clk(clk), .rst_n(run_n), .serial_in(line_in), .rx_data(rx_data),
               .rx_k(rx_k), .rx_valid(rx_valid), .locked(comma_locked),
               .code_err(code_err), .disp_err(disp_err));

    // RX: feed each decoded byte to the checker one bit at a time.
    // Invalid symbols are fed too, so the bit stream does not slip.
    logic [7:0] rbyte;
    logic [3:0] rcnt;
    always_ff @(posedge clk or negedge run_n)
        if (!run_n) begin rbyte <= 0; rcnt <= 0; end
        else if (prbs_mode && ((rx_valid && !rx_k) || code_err)) begin rbyte <= rx_data; rcnt <= 8; end
        else if (rcnt != 0) begin rbyte <= rbyte << 1; rcnt <= rcnt - 1; end

    prbs7_check chk (.clk(clk), .rst_n(run_n), .en(rcnt != 0), .bit_in(rbyte[7]),
                     .locked(prbs_locked), .error_count(err_count), .bit_count(bit_count));

`ifndef SYNTHESIS
    // assertions (immediate form, so Icarus runs them)
    logic [31:0] last_err;
    integer assert_fails = 0;
    logic was_run = 0;
    always @(negedge clk) begin
        if (run_n && was_run) begin
            if (rx_valid && !comma_locked && rx.werr != 7) begin
                assert_fails++; $error("rx_valid while unlocked"); end
            if (err_count < last_err) begin assert_fails++; $error("error count went down"); end
            if (err_count > bit_count) begin assert_fails++; $error("more errors than bits"); end
        end
        was_run = run_n;
        last_err = err_count;
    end
`endif
endmodule

module pcs_top (
    input  logic clk, rst_n,
    input  logic [4:0] awaddr,  input  logic awvalid, output logic awready,
    input  logic [31:0] wdata,  input  logic [3:0] wstrb,
    input  logic wvalid,        output logic wready,
    output logic [1:0] bresp,   output logic bvalid,  input  logic bready,
    input  logic [4:0] araddr,  input  logic arvalid, output logic arready,
    output logic [31:0] rdata,  output logic [1:0] rresp,
    output logic rvalid,        input  logic rready,
    input  logic serial_in,     output logic serial_out
);
    logic [2:0] ctrl;
    logic [31:0] inject, errs, bits;
    logic clk_locked, prbs_locked;
    axi_lite_regs regs (.clk, .rst_n, .awaddr, .awvalid, .awready, .wdata, .wstrb,
        .wvalid, .wready, .bresp, .bvalid, .bready, .araddr, .arvalid, .arready,
        .rdata, .rresp, .rvalid, .rready, .ctrl, .inject,
        .status({prbs_locked, clk_locked, ctrl[0]}), .err_count(errs), .bit_count(bits));
    pcs_core core (.clk, .rst_n, .enable(ctrl[0]), .prbs_mode(ctrl[1]), .loopback(ctrl[2]),
        .inject, .serial_in, .serial_out, .comma_locked(clk_locked), .prbs_locked,
        .err_count(errs), .bit_count(bits));
endmodule

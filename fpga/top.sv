// Tang Nano 9K loopback: jumper tx_pin -> rx_pin. Serial rate = 27 Mbit/s (board clock, no PLL).
// S1: inject 1 flip per 1000 bits. S2: 1 per 7 bits (drops lock). UART 115200 8N1, once a second.
module top (
    input  logic clk, btn1_n, btn2_n, rx_pin,
    output logic tx_pin, uart_tx,
    output logic [5:0] led          // active low
);
    logic [7:0] por = 0;
    logic rst_n = 0;
    always_ff @(posedge clk)
        if (por != 8'hFF) por <= por + 1; else rst_n <= 1;

    logic [1:0] s1, s2, rxs;
    always_ff @(posedge clk) begin
        s1 <= {s1[0], !btn1_n}; s2 <= {s2[0], !btn2_n}; rxs <= {rxs[0], rx_pin};
    end

    logic clock_up, comma_locked, prbs_locked;
    logic [31:0] errs, bits, inject;
    assign inject = s2[1] ? 32'd7 : s1[1] ? 32'd1000 : 32'd0;
    pcs_core core (.clk, .rst_n, .enable(1'b1), .prbs_mode(1'b1), .loopback(1'b0),
        .inject, .serial_in(rxs[1]), .serial_out(tx_pin), .comma_locked, .prbs_locked,
        .err_count(errs), .bit_count(bits));

    logic [24:0] sec = 0;
    logic tick, beat = 0;
    assign tick = (sec == 27_000_000 - 1);
    always_ff @(posedge clk) begin
        sec <= tick ? 25'd0 : sec + 1;
        if (tick) beat <= !beat;
    end
    assign led = ~{3'b000, beat, prbs_locked, comma_locked};

    // status line: "L=1 E=00000000 B=00000000\r\n"
    function automatic logic [7:0] hex(input logic [3:0] n);
        hex = (n < 10) ? 8'h30 + n : 8'h37 + n;
    endfunction
    logic [31:0] e_snap, b_snap;
    logic l_snap;
    logic [4:0] ci = 0;          // character index
    logic [3:0] bi = 0;          // bit index: start, 8 data, stop
    logic [7:0] bcnt = 0, ch;
    logic sending = 0;
    logic [9:0] frame;
    always @* begin
        ch = " ";
        case (ci)
            0: ch = "L";  1: ch = "=";  2: ch = l_snap ? "1" : "0";
            4: ch = "E";  5: ch = "=";
            15: ch = "B"; 16: ch = "=";
            25: ch = 8'h0D; 26: ch = 8'h0A;
            default: begin
                if (ci >= 6 && ci <= 13)  ch = hex(e_snap[(13 - ci) * 4 +: 4]);
                if (ci >= 17 && ci <= 24) ch = hex(b_snap[(24 - ci) * 4 +: 4]);
            end
        endcase
    end
    assign frame = {1'b1, ch, 1'b0};
    assign uart_tx = sending ? frame[bi] : 1'b1;
    always_ff @(posedge clk) begin
        if (tick && !sending) begin
            e_snap <= errs; b_snap <= bits; l_snap <= prbs_locked;
            sending <= 1; ci <= 0; bi <= 0; bcnt <= 0;
        end else if (sending) begin
            if (bcnt != 233) bcnt <= bcnt + 1;
            else begin
                bcnt <= 0;
                if (bi != 9) bi <= bi + 1;
                else begin
                    bi <= 0;
                    if (ci == 26) sending <= 0; else ci <= ci + 1;
                end
            end
        end
    end
endmodule

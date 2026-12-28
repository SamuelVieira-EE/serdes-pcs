// 0x00 CTRL    [0] enable, [1] PRBS mode, [2] internal loopback
// 0x04 STATUS  [0] TX enabled, [1] comma lock, [2] PRBS lock   (read only)
// 0x08 ERR_COUNT, 0x0C BIT_COUNT                                (read only)
// 0x10 INJECT  flip one line bit every N bits, 0 = off
module axi_lite_regs (
    input  logic clk, rst_n,
    input  logic [4:0] awaddr,  input  logic awvalid, output logic awready,
    input  logic [31:0] wdata,  input  logic [3:0] wstrb,
    input  logic wvalid,        output logic wready,
    output logic [1:0] bresp,   output logic bvalid,  input  logic bready,
    input  logic [4:0] araddr,  input  logic arvalid, output logic arready,
    output logic [31:0] rdata,  output logic [1:0] rresp,
    output logic rvalid,        input  logic rready,
    output logic [2:0] ctrl,    output logic [31:0] inject,
    input  logic [2:0] status,  input  logic [31:0] err_count, bit_count
);
    logic wgo, i_byte;
    integer i;
    assign wgo = awvalid && wvalid && !bvalid;   // take address and data together
    assign awready = wgo;
    assign wready = wgo;
    assign arready = !rvalid;
    assign bresp = 2'b00;
    assign rresp = 2'b00;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl <= 0; inject <= 0; bvalid <= 0; rvalid <= 0; rdata <= 0;
        end else begin
            if (wgo) begin
                bvalid <= 1;
                if (awaddr[4:2] == 0 && wstrb[0]) ctrl <= wdata[2:0];
                if (awaddr[4:2] == 4)
                    for (i = 0; i < 4; i = i + 1)
                        if (wstrb[i]) inject[8*i +: 8] <= wdata[8*i +: 8];
            end else if (bready) bvalid <= 0;
            if (arvalid && arready) begin
                rvalid <= 1;
                case (araddr[4:2])
                    3'd0: rdata <= {29'b0, ctrl};
                    3'd1: rdata <= {29'b0, status};
                    3'd2: rdata <= err_count;
                    3'd3: rdata <= bit_count;
                    3'd4: rdata <= inject;
                    default: rdata <= 0;
                endcase
            end else if (rready) rvalid <= 0;
        end
    end
endmodule

module async_fifo #(parameter int WIDTH = 9, parameter int DEPTH = 16) (
    input  logic wr_clk, wr_rst_n, wr_en,
    input  logic [WIDTH-1:0] wr_data,
    output logic full,
    input  logic rd_clk, rd_rst_n, rd_en,
    output logic [WIDTH-1:0] rd_data,
    output logic empty
);
    localparam int AW = $clog2(DEPTH);
    logic [WIDTH-1:0] mem [DEPTH];
    logic [AW:0] wb, wg, rb, rg, wg1, wg2, rg1, rg2, wbn, rbn;
    assign wbn = wb + (wr_en && !full);
    assign rbn = rb + (rd_en && !empty);
    assign full  = wg == {~rg2[AW:AW-1], rg2[AW-2:0]};
    assign empty = rg == wg2;
    always_ff @(posedge wr_clk or negedge wr_rst_n)
        if (!wr_rst_n) begin wb <= 0; wg <= 0; rg1 <= 0; rg2 <= 0; end
        else begin wb <= wbn; wg <= wbn ^ (wbn >> 1); rg1 <= rg; rg2 <= rg1; end
    always_ff @(posedge wr_clk)
        if (wr_en && !full) mem[wb[AW-1:0]] <= wr_data;
    always_ff @(posedge rd_clk or negedge rd_rst_n)
        if (!rd_rst_n) begin rb <= 0; rg <= 0; wg1 <= 0; wg2 <= 0; end
        else begin rb <= rbn; rg <= rbn ^ (rbn >> 1); wg1 <= wg; wg2 <= wg1; end
    always_ff @(posedge rd_clk)
        if (rd_en && !empty) rd_data <= mem[rb[AW-1:0]];
endmodule

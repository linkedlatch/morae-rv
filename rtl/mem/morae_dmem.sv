module morae_dmem
  import morae_pkg::*;
#(
  parameter int DEPTH = 8192  // in XLEN-bit words
) (
  input  logic  clk,
  /* verilator lint_off UNUSEDSIGNAL */
  input  word_t addr,
  /* verilator lint_on UNUSEDSIGNAL */
  input  word_t wdata,
  input  strb_t wstrb,
  output word_t rdata
);

  localparam int AW    = $clog2(DEPTH);
  localparam int OFF_W = $clog2(XLEN/8);

  word_t mem [DEPTH];

  initial begin
    string prog;
    if ($value$plusargs("prog=%s", prog)) $readmemh(prog, mem);
  end

  assign rdata = mem[addr[AW+OFF_W-1:OFF_W]];

  always_ff @(posedge clk) begin
    for (int i = 0; i < XLEN/8; i++) begin
      if (wstrb[i]) mem[addr[AW+OFF_W-1:OFF_W]][8*i +: 8] <= wdata[8*i +: 8];
    end
  end

endmodule

module morae_mem
  import morae_pkg::*;
#(
  parameter xlen_t BASE = 64'h8000_0000,
  parameter int    SIZE = 1 << 20
) (
  input  logic  clk,

  input  xlen_t i_addr,
  output xlen_t i_rdata,
  output logic  i_oor,

  input  xlen_t d_addr,
  input  xlen_t d_wdata,
  input  strb_t d_wstrb,
  output xlen_t d_rdata,
  output logic  d_oor
);

  localparam int DEPTH = SIZE / (XLEN/8);
  localparam int AW    = $clog2(DEPTH);
  localparam int OFF_W = $clog2(XLEN/8);

  xlen_t mem [DEPTH];

  function automatic logic in_range(xlen_t addr);
    return addr >= BASE && addr - BASE < xlen_t'(SIZE);
  endfunction

  function automatic logic [AW-1:0] index(xlen_t addr);
    xlen_t off = addr - BASE;
    return off[AW+OFF_W-1:OFF_W];
  endfunction

  initial begin
    string hex;
    if ($value$plusargs("hex=%s", hex)) $readmemh(hex, mem);
  end

  assign i_oor   = !in_range(i_addr);
  assign i_rdata = mem[index(i_addr)];

  assign d_oor   = !in_range(d_addr);
  assign d_rdata = mem[index(d_addr)];

  always_ff @(posedge clk) begin
    if (!d_oor) begin
      for (int i = 0; i < XLEN/8; i++) begin
        if (d_wstrb[i]) mem[index(d_addr)][8*i +: 8] <= d_wdata[8*i +: 8];
      end
    end
  end

endmodule

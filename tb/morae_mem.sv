// Unified memory with an instruction port and a data port, covering [BASE, BASE+SIZE).
module morae_mem
  import morae_pkg::*;
#(
  parameter word_t BASE = 64'h8000_0000,
  parameter int    SIZE = 1 << 20  // bytes
) (
  input  logic  clk,

  input  word_t i_addr,
  output word_t i_rdata,
  output logic  i_oor,  // out of range

  input  word_t d_addr,
  input  word_t d_wdata,
  input  strb_t d_wstrb,
  output word_t d_rdata,
  output logic  d_oor
);

  localparam int DEPTH = SIZE / (XLEN/8);
  localparam int AW    = $clog2(DEPTH);
  localparam int OFF_W = $clog2(XLEN/8);

  word_t mem [DEPTH];

  function automatic logic in_range(word_t addr);
    return addr >= BASE && addr - BASE < word_t'(SIZE);
  endfunction

  function automatic logic [AW-1:0] index(word_t addr);
    word_t off = addr - BASE;
    return off[AW+OFF_W-1:OFF_W];
  endfunction

  // +hex: objcopy -O verilog --verilog-data-width 8 --change-addresses -BASE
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

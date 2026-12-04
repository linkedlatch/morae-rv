module morae_imem
  import morae_pkg::*;
#(
  parameter int DEPTH = 8192  // in XLEN-bit words
) (
  /* verilator lint_off UNUSEDSIGNAL */
  input  word_t addr,
  /* verilator lint_on UNUSEDSIGNAL */
  output inst_t rdata
);

  localparam int AW    = $clog2(DEPTH);
  localparam int OFF_W = $clog2(XLEN/8);

  word_t mem [DEPTH];
  word_t line;

  initial begin
    string prog;
    if ($value$plusargs("prog=%s", prog)) $readmemh(prog, mem);
  end

  // Each XLEN-bit word holds XLEN/32 instructions; pick one by addr[OFF_W-1:2].
  assign line  = mem[addr[AW+OFF_W-1:OFF_W]];
  assign rdata = inst_t'(line >> {addr[OFF_W-1:2], 5'b0});

endmodule

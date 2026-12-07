module morae_mem
  import morae_pkg::*;
#(
  parameter xlen_t BASE = 64'h8000_0000,
  parameter int    SIZE = 1 << 20
) (
  input  logic  clk,

  input  xlen_t imem_addr,
  output xlen_t imem_rdata,
  output logic  imem_fault,

  input  xlen_t dmem_addr,
  input  xlen_t dmem_wdata,
  input  strb_t dmem_wstrb,
  output xlen_t dmem_rdata,
  output logic  dmem_fault
);

  localparam int DEPTH = SIZE / (XLEN/8);
  localparam int AW    = $clog2(DEPTH);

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

  assign imem_fault = !in_range(imem_addr);
  assign imem_rdata = mem[index(imem_addr)];

  assign dmem_fault = !in_range(dmem_addr);
  assign dmem_rdata = mem[index(dmem_addr)];

  always_ff @(posedge clk) begin
    if (!dmem_fault) begin
      for (int i = 0; i < XLEN/8; i++) begin
        if (dmem_wstrb[i]) mem[index(dmem_addr)][8*i +: 8] <= dmem_wdata[8*i +: 8];
      end
    end
  end

endmodule

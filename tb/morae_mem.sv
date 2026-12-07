module morae_mem
  import morae_pkg::*;
#(
  parameter xlen_t BASE,
  parameter int    SIZE
) (
  input  logic  clk,

  input  xlen_t imem_addr,
  output inst_t imem_rdata,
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
    return AW'((addr - BASE) >> OFF_W);
  endfunction

  initial begin
    string hex;
    if ($value$plusargs("hex=%s", hex)) $readmemh(hex, mem);
  end

  assign imem_fault = !in_range(imem_addr);
  assign imem_rdata = inst_t'({mem[index(imem_addr) + 1'b1], mem[index(imem_addr)]}
                              >> {imem_addr[OFF_W-1:1], 4'b0000});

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

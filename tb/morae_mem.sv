module morae_mem
  import morae_pkg::*;
#(
  parameter xlen_t Base,
  parameter int    SizeBytes
) (
  input  logic   clk_i,

  input  xlen_t  imem_addr_i,
  output instr_t imem_rdata_o,
  output logic   imem_fault_o,

  input  xlen_t  dmem_addr_i,
  input  xlen_t  dmem_wdata_i,
  input  strb_t  dmem_wstrb_i,
  output xlen_t  dmem_rdata_o,
  output logic   dmem_fault_o
);

  localparam int DEPTH = SizeBytes / (XLEN/8);
  localparam int IDX_W = $clog2(DEPTH);

  xlen_t mem [DEPTH];

  function automatic logic in_range(xlen_t addr);
    return addr >= Base && addr - Base < xlen_t'(SizeBytes);
  endfunction

  function automatic logic [IDX_W-1:0] index(xlen_t addr);
    return IDX_W'((addr - Base) >> BYTE_OFFSET_W);
  endfunction

  initial begin
    string hex_path;
    if ($value$plusargs("hex=%s", hex_path)) $readmemh(hex_path, mem);
  end

  assign imem_fault_o = !in_range(imem_addr_i);
  assign imem_rdata_o = instr_t'({mem[index(imem_addr_i) + 1'b1], mem[index(imem_addr_i)]}
                                 >> {imem_addr_i[BYTE_OFFSET_W-1:1], 4'b0000});

  assign dmem_fault_o = !in_range(dmem_addr_i);
  assign dmem_rdata_o = mem[index(dmem_addr_i)];

  always_ff @(posedge clk_i) begin
    if (!dmem_fault_o) begin
      for (int i = 0; i < XLEN/8; i++) begin
        if (dmem_wstrb_i[i]) mem[index(dmem_addr_i)][8*i +: 8] <= dmem_wdata_i[8*i +: 8];
      end
    end
  end

endmodule

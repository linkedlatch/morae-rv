module morae_single_cycle_syn
  import morae_pkg::*;
#(
  parameter xlen_t ResetVector,
  parameter bit    ExtC
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic exc_instr_misaligned_o,
  output logic exc_illegal_instr_o,
  output logic exc_load_misaligned_o,
  output logic exc_store_misaligned_o
);

  xlen_t  imem_addr, dmem_addr, dmem_wdata, dmem_rdata;
  instr_t imem_rdata;
  logic   dmem_re;
  strb_t  dmem_wstrb;

  morae_single_cycle_core #(
    .ResetVector (ResetVector),
    .ExtC        (ExtC)
  ) u_core (
    .clk_i,
    .rst_ni,
    .imem_addr_o  (imem_addr),
    .imem_rdata_i (imem_rdata),
    .dmem_addr_o  (dmem_addr),
    .dmem_re_o    (dmem_re),
    .dmem_wdata_o (dmem_wdata),
    .dmem_wstrb_o (dmem_wstrb),
    .dmem_rdata_i (dmem_rdata),
    .exc_instr_misaligned_o,
    .exc_illegal_instr_o,
    .exc_load_misaligned_o,
    .exc_store_misaligned_o
  );

  morae_mem_comb u_mem (
    .clk       (clk_i),
    .imem_addr (imem_addr[19:1]),
    .imem_rdata,
    .dmem_addr (dmem_addr[19:3]),
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata
  );

endmodule

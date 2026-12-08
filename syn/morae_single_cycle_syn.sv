module morae_single_cycle_syn
  import morae_pkg::*;
#(
  parameter xlen_t RESET_PC
) (
  input  logic clk,
  input  logic rst_n,
  output logic exc_illegal,
  output logic exc_mem_misaligned
);

  xlen_t imem_addr, dmem_addr, dmem_wdata, dmem_rdata;
  inst_t imem_rdata;
  logic  dmem_re;
  strb_t dmem_wstrb;

  morae_single_cycle_core #(
    .RESET_PC (RESET_PC)
  ) u_core (
    .clk,
    .rst_n,
    .imem_addr,
    .imem_rdata,
    .dmem_addr,
    .dmem_re,
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata,
    .exc_illegal,
    .exc_mem_misaligned,
    .commit ()
  );

  morae_mem_comb u_mem (
    .clk,
    .imem_addr  (imem_addr[19:1]),
    .imem_rdata,
    .dmem_addr  (dmem_addr[19:3]),
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata
  );

endmodule

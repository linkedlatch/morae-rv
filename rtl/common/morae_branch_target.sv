module morae_branch_target
  import morae_pkg::*;
(
  input  xlen_t pc_i,
  input  xlen_t rs1_data_i,
  input  xlen_t imm_i,
  input  logic  jalr_i,
  output xlen_t target_o
);

  xlen_t base, sum;

  assign base     = jalr_i ? rs1_data_i : pc_i;
  assign sum      = base + imm_i;
  assign target_o = {sum[XLEN-1:1], sum[0] && !jalr_i};

endmodule

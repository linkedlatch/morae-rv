module morae_regfile
  import morae_pkg::*;
(
  input  logic      clk_i,

  input  reg_addr_t rs1_addr_i,
  input  reg_addr_t rs2_addr_i,
  output xlen_t     rs1_data_o,
  output xlen_t     rs2_data_o,

  input  logic      rd_write_i,
  input  reg_addr_t rd_addr_i,
  input  xlen_t     rd_data_i
);

  xlen_t regs [1:31];

  assign rs1_data_o = (rs1_addr_i == '0) ? '0 : regs[rs1_addr_i];
  assign rs2_data_o = (rs2_addr_i == '0) ? '0 : regs[rs2_addr_i];

  always_ff @(posedge clk_i) begin
    if (rd_write_i && rd_addr_i != '0) regs[rd_addr_i] <= rd_data_i;
  end

endmodule

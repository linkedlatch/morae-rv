module morae_branch_unit
  import morae_pkg::*;
(
  input  xlen_t        operand_a_i,
  input  xlen_t        operand_b_i,
  input  branch_cond_e cond_i,
  output logic         taken_o
);

  always_comb begin
    unique case (cond_i)
      BRANCH_EQ:  taken_o = operand_a_i == operand_b_i;
      BRANCH_NE:  taken_o = operand_a_i != operand_b_i;
      BRANCH_LT:  taken_o = $signed(operand_a_i) <  $signed(operand_b_i);
      BRANCH_GE:  taken_o = $signed(operand_a_i) >= $signed(operand_b_i);
      BRANCH_LTU: taken_o = operand_a_i <  operand_b_i;
      BRANCH_GEU: taken_o = operand_a_i >= operand_b_i;
      default:    taken_o = 1'b0;
    endcase
  end

endmodule

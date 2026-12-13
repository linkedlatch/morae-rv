module morae_amo_alu
  import morae_pkg::*;
(
  input  xlen_t   operand_a_i,
  input  xlen_t   operand_b_i,
  input  amo_op_e op_i,
  input  logic    word_i,
  output xlen_t   result_o
);

  xlen_t operand_b;
  logic  lt, ltu;

  assign operand_b = word_i ? sext32(operand_b_i[31:0]) : operand_b_i;
  assign lt        = $signed(operand_a_i) < $signed(operand_b);
  assign ltu       = operand_a_i < operand_b;

  always_comb begin
    unique case (op_i)
      AMO_OP_SWAP: result_o = operand_b;
      AMO_OP_ADD:  result_o = operand_a_i + operand_b;
      AMO_OP_XOR:  result_o = operand_a_i ^ operand_b;
      AMO_OP_AND:  result_o = operand_a_i & operand_b;
      AMO_OP_OR:   result_o = operand_a_i | operand_b;
      AMO_OP_MIN:  result_o = lt  ? operand_a_i : operand_b;
      AMO_OP_MAX:  result_o = lt  ? operand_b   : operand_a_i;
      AMO_OP_MINU: result_o = ltu ? operand_a_i : operand_b;
      AMO_OP_MAXU: result_o = ltu ? operand_b   : operand_a_i;
      default:     result_o = '0;
    endcase
  end

endmodule

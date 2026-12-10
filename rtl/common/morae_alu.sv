module morae_alu
  import morae_pkg::*;
(
  input  xlen_t   operand_a_i,
  input  xlen_t   operand_b_i,
  input  alu_op_e op_i,
  input  logic    word_i,
  output xlen_t   result_o
);

  localparam int SHAMT_W = $clog2(XLEN);

  function automatic xlen_t reverse(xlen_t x);
    for (int i = 0; i < XLEN; i++) reverse[i] = x[XLEN-1-i];
  endfunction

  xlen_t              operand_a_ext, operand_b_addend, sum, shift_in, shift_out, res;
  logic               sub, carry, lt, ltu;
  logic [SHAMT_W-1:0] shamt;

  always_comb begin
    operand_a_ext = operand_a_i;
    shamt         = operand_b_i[SHAMT_W-1:0];
    if (word_i) begin
      operand_a_ext = (op_i == ALU_SRA) ? sext32(operand_a_i[31:0]) : zext32(operand_a_i[31:0]);
      shamt[SHAMT_W-1] = 1'b0;
    end
  end

  assign sub              = op_i inside {ALU_SUB, ALU_SLT, ALU_SLTU};
  assign operand_b_addend = sub ? ~operand_b_i : operand_b_i;
  assign {carry, sum}     = {1'b0, operand_a_ext} + {1'b0, operand_b_addend} + (XLEN+1)'(sub);
  assign ltu              = !carry;
  assign lt               = (operand_a_ext[XLEN-1] == operand_b_i[XLEN-1])
                          ? sum[XLEN-1] : operand_a_ext[XLEN-1];

  assign shift_in  = (op_i == ALU_SLL) ? reverse(operand_a_ext) : operand_a_ext;
  assign shift_out = xlen_t'($signed({op_i == ALU_SRA && operand_a_ext[XLEN-1], shift_in})
                             >>> shamt);

  always_comb begin
    unique case (op_i)
      ALU_ADD,
      ALU_SUB:  res = sum;
      ALU_SLL:  res = reverse(shift_out);
      ALU_SLT:  res = xlen_t'(lt);
      ALU_SLTU: res = xlen_t'(ltu);
      ALU_XOR:  res = operand_a_ext ^ operand_b_i;
      ALU_SRL,
      ALU_SRA:  res = shift_out;
      ALU_OR:   res = operand_a_ext | operand_b_i;
      ALU_AND:  res = operand_a_ext & operand_b_i;
      default:  res = '0;
    endcase
  end

  assign result_o = word_i ? sext32(res[31:0]) : res;

endmodule

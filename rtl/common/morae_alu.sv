module morae_alu
  import morae_pkg::*;
#(
  parameter bit ExtB
) (
  input  xlen_t        operand_a_i,
  input  xlen_t        operand_b_i,
  input  alu_op_e      op_i,
  input  logic         word_i,
  input  logic         uw_i,
  input  branch_cond_e branch_cond_i,
  output xlen_t        result_o,
  output logic         branch_taken_o
);

  localparam int SHAMT_W = $clog2(XLEN);

  function automatic xlen_t reverse(xlen_t x);
    for (int i = 0; i < XLEN; i++) reverse[i] = x[XLEN-1-i];
  endfunction

  xlen_t              operand_a_ext, adder_operand_a, operand_b_addend, sum, shift_in, shift_out;
  xlen_t              bitmanip_result, res;
  logic               sub, carry, eq, lt, ltu;
  logic [SHAMT_W-1:0] shamt;

  always_comb begin
    operand_a_ext = operand_a_i;
    shamt         = operand_b_i[SHAMT_W-1:0];
    if (word_i) begin
      operand_a_ext = (op_i == ALU_SRA) ? sext32(operand_a_i[31:0]) : zext32(operand_a_i[31:0]);
      shamt[SHAMT_W-1] = 1'b0;
    end
    if (uw_i) operand_a_ext = zext32(operand_a_i[31:0]);
  end

  always_comb begin
    adder_operand_a = operand_a_ext;
    if (ExtB) begin
      unique case (op_i)
        ALU_SH1ADD: adder_operand_a = operand_a_ext << 1;
        ALU_SH2ADD: adder_operand_a = operand_a_ext << 2;
        ALU_SH3ADD: adder_operand_a = operand_a_ext << 3;
        default:    adder_operand_a = operand_a_ext;
      endcase
    end
  end

  assign sub              = op_i inside {ALU_SUB, ALU_SLT, ALU_SLTU}
                         || (ExtB && op_i inside {ALU_MAX, ALU_MAXU, ALU_MIN, ALU_MINU});
  assign operand_b_addend = sub ? ~operand_b_i : operand_b_i;
  assign {carry, sum}     = {1'b0, adder_operand_a} + {1'b0, operand_b_addend} + (XLEN+1)'(sub);
  assign eq               = sum == '0;
  assign ltu              = !carry;
  assign lt               = (operand_a_ext[XLEN-1] == operand_b_i[XLEN-1])
                          ? sum[XLEN-1] : operand_a_ext[XLEN-1];

  always_comb begin
    unique case (branch_cond_i)
      BRANCH_EQ:  branch_taken_o = eq;
      BRANCH_NE:  branch_taken_o = !eq;
      BRANCH_LT:  branch_taken_o = lt;
      BRANCH_GE:  branch_taken_o = !lt;
      BRANCH_LTU: branch_taken_o = ltu;
      BRANCH_GEU: branch_taken_o = !ltu;
      default:    branch_taken_o = 1'b0;
    endcase
  end

  assign shift_in  = (op_i == ALU_SLL) ? reverse(operand_a_ext) : operand_a_ext;
  assign shift_out = xlen_t'($signed({op_i == ALU_SRA && operand_a_ext[XLEN-1], shift_in})
                             >>> shamt);

  if (ExtB) begin : gen_bitmanip
    function automatic logic [SHAMT_W:0] ctz(xlen_t x);
      ctz = (SHAMT_W+1)'(XLEN);
      for (int i = XLEN-1; i >= 0; i--) if (x[i]) ctz = (SHAMT_W+1)'(i);
    endfunction

    function automatic xlen_t ror(xlen_t x, logic [SHAMT_W-1:0] n);
      return xlen_t'({x, x} >> n);
    endfunction

    function automatic logic [31:0] ror32(logic [31:0] x, logic [4:0] n);
      return 32'({x, x} >> n);
    endfunction

    xlen_t              clz_in, ctz_in, rotate_right, rotate_left, orc_b, rev8, bit_mask;
    logic [SHAMT_W-1:0] bit_index;

    assign clz_in    = word_i ? {operand_a_i[31:0], {(XLEN-32){1'b1}}} : operand_a_i;
    assign ctz_in    = word_i ? {{(XLEN-32){1'b1}}, operand_a_i[31:0]} : operand_a_i;
    assign bit_index = operand_b_i[SHAMT_W-1:0];
    assign bit_mask  = xlen_t'(1) << bit_index;

    assign rotate_right = word_i ? xlen_t'(ror32(operand_a_i[31:0], shamt[4:0]))
                                 : ror(operand_a_i, shamt);
    assign rotate_left  = word_i ? xlen_t'(ror32(operand_a_i[31:0], 5'(-shamt[4:0])))
                                 : ror(operand_a_i, -shamt);

    always_comb begin
      for (int i = 0; i < XLEN/8; i++) begin
        orc_b[8*i +: 8] = {8{|operand_a_i[8*i +: 8]}};
        rev8[8*i +: 8]  = operand_a_i[8*(XLEN/8-1-i) +: 8];
      end
    end

    always_comb begin
      unique case (op_i)
        ALU_ANDN:      bitmanip_result = operand_a_i & ~operand_b_i;
        ALU_ORN:       bitmanip_result = operand_a_i | ~operand_b_i;
        ALU_XNOR:      bitmanip_result = ~(operand_a_i ^ operand_b_i);
        ALU_CLZ:       bitmanip_result = xlen_t'(ctz(reverse(clz_in)));
        ALU_CTZ:       bitmanip_result = xlen_t'(ctz(ctz_in));
        ALU_CPOP:      bitmanip_result = xlen_t'($countones(operand_a_ext));
        ALU_MAX:       bitmanip_result = lt  ? operand_b_i : operand_a_i;
        ALU_MAXU:      bitmanip_result = ltu ? operand_b_i : operand_a_i;
        ALU_MIN:       bitmanip_result = lt  ? operand_a_i : operand_b_i;
        ALU_MINU:      bitmanip_result = ltu ? operand_a_i : operand_b_i;
        ALU_SEXT_B:    bitmanip_result = {{(XLEN-8){operand_a_i[7]}}, operand_a_i[7:0]};
        ALU_SEXT_H:    bitmanip_result = {{(XLEN-16){operand_a_i[15]}}, operand_a_i[15:0]};
        ALU_ZEXT_H:    bitmanip_result = {{(XLEN-16){1'b0}}, operand_a_i[15:0]};
        ALU_ROL:       bitmanip_result = rotate_left;
        ALU_ROR:       bitmanip_result = rotate_right;
        ALU_ORC_B:     bitmanip_result = orc_b;
        ALU_REV8:      bitmanip_result = rev8;
        ALU_BCLR:      bitmanip_result = operand_a_i & ~bit_mask;
        ALU_BEXT:      bitmanip_result = xlen_t'(operand_a_i[bit_index]);
        ALU_BINV:      bitmanip_result = operand_a_i ^ bit_mask;
        ALU_BSET:      bitmanip_result = operand_a_i | bit_mask;
        ALU_CZERO_EQZ: bitmanip_result = (operand_b_i == '0) ? '0 : operand_a_i;
        ALU_CZERO_NEZ: bitmanip_result = (operand_b_i != '0) ? '0 : operand_a_i;
        default:       bitmanip_result = '0;
      endcase
    end
  end else begin : gen_no_bitmanip
    assign bitmanip_result = '0;
  end

  always_comb begin
    unique case (op_i)
      ALU_ADD,
      ALU_SUB,
      ALU_SH1ADD,
      ALU_SH2ADD,
      ALU_SH3ADD: res = sum;
      ALU_SLL:    res = reverse(shift_out);
      ALU_SLT:    res = xlen_t'(lt);
      ALU_SLTU:   res = xlen_t'(ltu);
      ALU_XOR:    res = operand_a_ext ^ operand_b_i;
      ALU_SRL,
      ALU_SRA:    res = shift_out;
      ALU_OR:     res = operand_a_ext | operand_b_i;
      ALU_AND:    res = operand_a_ext & operand_b_i;
      default:    res = bitmanip_result;
    endcase
  end

  assign result_o = word_i ? sext32(res[31:0]) : res;

endmodule

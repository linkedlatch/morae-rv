module morae_imm_gen
  import morae_pkg::*;
(
  input  logic [31:7] inst,
  input  imm_sel_t    sel,
  output word_t       imm
);

  always_comb begin
    unique case (sel)
      IMM_I:   imm = {{(XLEN-12){inst[31]}}, inst[31:20]};
      IMM_S:   imm = {{(XLEN-12){inst[31]}}, inst[31:25], inst[11:7]};
      IMM_B:   imm = {{(XLEN-12){inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0};
      IMM_U:   imm = {{(XLEN-32){inst[31]}}, inst[31:12], 12'b0};
      IMM_J:   imm = {{(XLEN-20){inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0};
      default: imm = 'x;
    endcase
  end

endmodule

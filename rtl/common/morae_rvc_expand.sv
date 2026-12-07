module morae_rvc_expand
  import morae_pkg::*;
(
  input  inst_t inst,
  output inst_t inst_exp,
  output logic  compressed
);

  function automatic inst_t enc_r(logic [6:0] funct7, reg_addr_t rs2, reg_addr_t rs1,
                                  logic [2:0] funct3, reg_addr_t rd, opcode_t opc);
    return {funct7, rs2, rs1, funct3, rd, opc};
  endfunction

  function automatic inst_t enc_i(logic [11:0] imm, reg_addr_t rs1, logic [2:0] funct3,
                                  reg_addr_t rd, opcode_t opc);
    return {imm, rs1, funct3, rd, opc};
  endfunction

  function automatic inst_t enc_s(logic [11:0] imm, reg_addr_t rs2, reg_addr_t rs1,
                                  logic [2:0] funct3, opcode_t opc);
    return {imm[11:5], rs2, rs1, funct3, imm[4:0], opc};
  endfunction

  function automatic inst_t enc_b(logic [12:1] imm, reg_addr_t rs1, logic [2:0] funct3);
    return {imm[12], imm[10:5], 5'd0, rs1, funct3, imm[4:1], imm[11], OPC_BRANCH};
  endfunction

  function automatic inst_t enc_j(logic [20:1] imm, reg_addr_t rd);
    return {imm[20], imm[10:1], imm[11], imm[19:12], rd, OPC_JAL};
  endfunction

  logic [2:0] funct3;
  reg_addr_t  rd, rs2, rs1_p, rd_p;
  logic [5:0] imm6;

  logic [11:0] imm_addi4spn, imm_lw, imm_ld, imm_lwsp, imm_ldsp, imm_swsp, imm_sdsp;
  logic [11:0] imm_addi16sp, imm_ci;
  logic [19:0] imm_lui;
  logic [12:1] imm_br;
  logic [20:1] imm_jal;

  assign compressed = inst[1:0] != 2'b11;

  assign funct3 = inst[15:13];
  assign rd     = inst[11:7];
  assign rs2    = inst[6:2];
  assign rs1_p  = {2'b01, inst[9:7]};
  assign rd_p   = {2'b01, inst[4:2]};
  assign imm6   = {inst[12], inst[6:2]};

  assign imm_ci       = {{6{imm6[5]}}, imm6};
  assign imm_addi4spn = {2'b0, inst[10:7], inst[12:11], inst[5], inst[6], 2'b0};
  assign imm_lw       = {5'b0, inst[5], inst[12:10], inst[6], 2'b0};
  assign imm_ld       = {4'b0, inst[6:5], inst[12:10], 3'b0};
  assign imm_lwsp     = {4'b0, inst[3:2], inst[12], inst[6:4], 2'b0};
  assign imm_ldsp     = {3'b0, inst[4:2], inst[12], inst[6:5], 3'b0};
  assign imm_swsp     = {4'b0, inst[8:7], inst[12:9], 2'b0};
  assign imm_sdsp     = {3'b0, inst[9:7], inst[12:10], 3'b0};
  assign imm_addi16sp = {{3{inst[12]}}, inst[4:3], inst[5], inst[2], inst[6], 4'b0};
  assign imm_lui      = {{14{inst[12]}}, inst[12], inst[6:2]};
  assign imm_br       = {{5{inst[12]}}, inst[6:5], inst[2], inst[11:10], inst[4:3]};
  assign imm_jal      = {{10{inst[12]}}, inst[8], inst[10:9], inst[6], inst[7], inst[2],
                         inst[11], inst[5:3]};

  always_comb begin
    inst_exp = '0;
    unique case (inst[1:0])
      2'b00: begin
        unique case (funct3)
          3'b000: if (imm_addi4spn != '0)
                    inst_exp = enc_i(imm_addi4spn, 5'd2, 3'b000, rd_p, OPC_OP_IMM);
          3'b001: inst_exp = enc_i(imm_ld, rs1_p, 3'b011, rd_p, OPC_LOAD_FP);
          3'b010: inst_exp = enc_i(imm_lw, rs1_p, 3'b010, rd_p, OPC_LOAD);
          3'b011: inst_exp = enc_i(imm_ld, rs1_p, 3'b011, rd_p, OPC_LOAD);
          3'b101: inst_exp = enc_s(imm_ld, rd_p, rs1_p, 3'b011, OPC_STORE_FP);
          3'b110: inst_exp = enc_s(imm_lw, rd_p, rs1_p, 3'b010, OPC_STORE);
          3'b111: inst_exp = enc_s(imm_ld, rd_p, rs1_p, 3'b011, OPC_STORE);
          default: ;
        endcase
      end
      2'b01: begin
        unique case (funct3)
          3'b000: inst_exp = enc_i(imm_ci, rd, 3'b000, rd, OPC_OP_IMM);
          3'b001: if (rd != '0) inst_exp = enc_i(imm_ci, rd, 3'b000, rd, OPC_OP_IMM_32);
          3'b010: inst_exp = enc_i(imm_ci, 5'd0, 3'b000, rd, OPC_OP_IMM);
          3'b011: begin
            if (rd == 5'd2) begin
              if (imm_addi16sp != '0) inst_exp = enc_i(imm_addi16sp, 5'd2, 3'b000, 5'd2, OPC_OP_IMM);
            end else if (imm6 != '0) begin
              inst_exp = {imm_lui, rd, OPC_LUI};
            end
          end
          3'b100: begin
            unique case (inst[11:10])
              2'b00: inst_exp = enc_i({6'b000000, imm6}, rs1_p, 3'b101, rs1_p, OPC_OP_IMM);
              2'b01: inst_exp = enc_i({6'b010000, imm6}, rs1_p, 3'b101, rs1_p, OPC_OP_IMM);
              2'b10: inst_exp = enc_i(imm_ci, rs1_p, 3'b111, rs1_p, OPC_OP_IMM);
              default: begin
                unique case ({inst[12], inst[6:5]})
                  3'b000:  inst_exp = enc_r(7'b0100000, rd_p, rs1_p, 3'b000, rs1_p, OPC_OP);
                  3'b001:  inst_exp = enc_r(7'b0000000, rd_p, rs1_p, 3'b100, rs1_p, OPC_OP);
                  3'b010:  inst_exp = enc_r(7'b0000000, rd_p, rs1_p, 3'b110, rs1_p, OPC_OP);
                  3'b011:  inst_exp = enc_r(7'b0000000, rd_p, rs1_p, 3'b111, rs1_p, OPC_OP);
                  3'b100:  inst_exp = enc_r(7'b0100000, rd_p, rs1_p, 3'b000, rs1_p, OPC_OP_32);
                  3'b101:  inst_exp = enc_r(7'b0000000, rd_p, rs1_p, 3'b000, rs1_p, OPC_OP_32);
                  default: ;
                endcase
              end
            endcase
          end
          3'b101: inst_exp = enc_j(imm_jal, 5'd0);
          3'b110: inst_exp = enc_b(imm_br, rs1_p, 3'b000);
          default: inst_exp = enc_b(imm_br, rs1_p, 3'b001);
        endcase
      end
      2'b10: begin
        unique case (funct3)
          3'b000: inst_exp = enc_i({6'b000000, imm6}, rd, 3'b001, rd, OPC_OP_IMM);
          3'b001: inst_exp = enc_i(imm_ldsp, 5'd2, 3'b011, rd, OPC_LOAD_FP);
          3'b010: if (rd != '0) inst_exp = enc_i(imm_lwsp, 5'd2, 3'b010, rd, OPC_LOAD);
          3'b011: if (rd != '0) inst_exp = enc_i(imm_ldsp, 5'd2, 3'b011, rd, OPC_LOAD);
          3'b100: begin
            if (!inst[12]) begin
              if (rs2 != '0)     inst_exp = enc_r(7'b0000000, rs2, 5'd0, 3'b000, rd, OPC_OP);
              else if (rd != '0) inst_exp = enc_i(12'd0, rd, 3'b000, 5'd0, OPC_JALR);
            end else begin
              if (rs2 != '0)     inst_exp = enc_r(7'b0000000, rs2, rd, 3'b000, rd, OPC_OP);
              else if (rd != '0) inst_exp = enc_i(12'd0, rd, 3'b000, 5'd1, OPC_JALR);
              else               inst_exp = enc_i(12'd1, 5'd0, 3'b000, 5'd0, OPC_SYSTEM);
            end
          end
          3'b101: inst_exp = enc_s(imm_sdsp, rs2, 5'd2, 3'b011, OPC_STORE_FP);
          3'b110: inst_exp = enc_s(imm_swsp, rs2, 5'd2, 3'b010, OPC_STORE);
          default: inst_exp = enc_s(imm_sdsp, rs2, 5'd2, 3'b011, OPC_STORE);
        endcase
      end
      default: inst_exp = inst;
    endcase
  end

endmodule

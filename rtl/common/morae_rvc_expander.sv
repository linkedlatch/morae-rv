module morae_rvc_expander
  import morae_pkg::*;
(
  input  instr_t instr_i,
  output instr_t instr_expanded_o,
  output logic   compressed_o
);

  function automatic instr_t enc_r(logic [6:0] funct7, reg_addr_t rs2, reg_addr_t rs1,
                                   logic [2:0] funct3, reg_addr_t rd, opcode_e opc);
    return {funct7, rs2, rs1, funct3, rd, opc};
  endfunction

  function automatic instr_t enc_i(logic [11:0] imm, reg_addr_t rs1, logic [2:0] funct3,
                                   reg_addr_t rd, opcode_e opc);
    return {imm, rs1, funct3, rd, opc};
  endfunction

  function automatic instr_t enc_s(logic [11:0] imm, reg_addr_t rs2, reg_addr_t rs1,
                                   logic [2:0] funct3, opcode_e opc);
    return {imm[11:5], rs2, rs1, funct3, imm[4:0], opc};
  endfunction

  function automatic instr_t enc_b(logic [12:1] imm, reg_addr_t rs1, logic [2:0] funct3);
    return {imm[12], imm[10:5], 5'd0, rs1, funct3, imm[4:1], imm[11], OPCODE_BRANCH};
  endfunction

  function automatic instr_t enc_j(logic [20:1] imm, reg_addr_t rd);
    return {imm[20], imm[10:1], imm[11], imm[19:12], rd, OPCODE_JAL};
  endfunction

  logic [1:0] op;
  logic [2:0] funct3;
  logic [3:0] cr_funct4;
  logic [5:0] funct6;
  logic [1:0] ca_funct2, cb_funct2;
  logic       clh_funct1;
  logic [4:0] cu_funct5;
  reg_addr_t  rd_rs1, rs2, rs1p_rdp, rdp_rs2p;
  logic [5:0] imm6;

  logic [11:0] ci_imm, ciw_imm, cl_w_imm, cl_d_imm, ci_w_imm, ci_d_imm, css_w_imm, css_d_imm;
  logic [11:0] ci_addi16sp_imm, clb_imm, clh_imm;
  logic [19:0] ci_lui_imm;
  logic [12:1] cb_imm;
  logic [20:1] cj_imm;

  assign compressed_o = instr_i[1:0] != 2'b11;

  assign op         = instr_i[1:0];
  assign funct3     = instr_i[15:13];
  assign cr_funct4  = instr_i[15:12];
  assign funct6     = instr_i[15:10];
  assign ca_funct2  = instr_i[6:5];
  assign cb_funct2  = instr_i[11:10];
  assign clh_funct1 = instr_i[6];
  assign cu_funct5  = instr_i[6:2];
  assign rd_rs1     = instr_i[11:7];
  assign rs2        = instr_i[6:2];
  assign rs1p_rdp   = {2'b01, instr_i[9:7]};
  assign rdp_rs2p   = {2'b01, instr_i[4:2]};
  assign imm6       = {instr_i[12], instr_i[6:2]};

  assign ci_imm          = {{6{imm6[5]}}, imm6};
  assign ciw_imm         = {2'b0, instr_i[10:7], instr_i[12:11], instr_i[5], instr_i[6], 2'b0};
  assign cl_w_imm        = {5'b0, instr_i[5], instr_i[12:10], instr_i[6], 2'b0};
  assign cl_d_imm        = {4'b0, instr_i[6:5], instr_i[12:10], 3'b0};
  assign ci_w_imm        = {4'b0, instr_i[3:2], instr_i[12], instr_i[6:4], 2'b0};
  assign ci_d_imm        = {3'b0, instr_i[4:2], instr_i[12], instr_i[6:5], 3'b0};
  assign css_w_imm       = {4'b0, instr_i[8:7], instr_i[12:9], 2'b0};
  assign css_d_imm       = {3'b0, instr_i[9:7], instr_i[12:10], 3'b0};
  assign clb_imm         = {10'b0, instr_i[5], instr_i[6]};
  assign clh_imm         = {10'b0, instr_i[5], 1'b0};
  assign ci_addi16sp_imm = {{3{instr_i[12]}}, instr_i[4:3], instr_i[5], instr_i[2], instr_i[6],
                            4'b0};
  assign ci_lui_imm      = {{14{instr_i[12]}}, instr_i[12], instr_i[6:2]};
  assign cb_imm          = {{5{instr_i[12]}}, instr_i[6:5], instr_i[2], instr_i[11:10],
                            instr_i[4:3]};
  assign cj_imm          = {{10{instr_i[12]}}, instr_i[8], instr_i[10:9], instr_i[6], instr_i[7],
                            instr_i[2], instr_i[11], instr_i[5:3]};

  always_comb begin
    instr_expanded_o = '0;
    unique case (op)
      2'b00: begin
        unique case (funct3)
          3'b000: if (ciw_imm != '0)
                    instr_expanded_o = enc_i(ciw_imm, 5'd2, 3'b000, rdp_rs2p, OPCODE_OP_IMM);
          3'b001: instr_expanded_o = enc_i(cl_d_imm, rs1p_rdp, 3'b011, rdp_rs2p, OPCODE_LOAD_FP);
          3'b010: instr_expanded_o = enc_i(cl_w_imm, rs1p_rdp, 3'b010, rdp_rs2p, OPCODE_LOAD);
          3'b011: instr_expanded_o = enc_i(cl_d_imm, rs1p_rdp, 3'b011, rdp_rs2p, OPCODE_LOAD);
          3'b100: begin
            unique case (funct6)
              6'b100000: instr_expanded_o =
                           enc_i(clb_imm, rs1p_rdp, 3'b100, rdp_rs2p, OPCODE_LOAD);
              6'b100001: instr_expanded_o = clh_funct1
                           ? enc_i(clh_imm, rs1p_rdp, 3'b001, rdp_rs2p, OPCODE_LOAD)
                           : enc_i(clh_imm, rs1p_rdp, 3'b101, rdp_rs2p, OPCODE_LOAD);
              6'b100010: instr_expanded_o =
                           enc_s(clb_imm, rdp_rs2p, rs1p_rdp, 3'b000, OPCODE_STORE);
              6'b100011: if (!clh_funct1) instr_expanded_o =
                           enc_s(clh_imm, rdp_rs2p, rs1p_rdp, 3'b001, OPCODE_STORE);
              default: ;
            endcase
          end
          3'b101: instr_expanded_o = enc_s(cl_d_imm, rdp_rs2p, rs1p_rdp, 3'b011, OPCODE_STORE_FP);
          3'b110: instr_expanded_o = enc_s(cl_w_imm, rdp_rs2p, rs1p_rdp, 3'b010, OPCODE_STORE);
          3'b111: instr_expanded_o = enc_s(cl_d_imm, rdp_rs2p, rs1p_rdp, 3'b011, OPCODE_STORE);
          default: ;
        endcase
      end
      2'b01: begin
        unique case (funct3)
          3'b000: instr_expanded_o = enc_i(ci_imm, rd_rs1, 3'b000, rd_rs1, OPCODE_OP_IMM);
          3'b001: if (rd_rs1 != '0)
                    instr_expanded_o = enc_i(ci_imm, rd_rs1, 3'b000, rd_rs1, OPCODE_OP_IMM_32);
          3'b010: instr_expanded_o = enc_i(ci_imm, 5'd0, 3'b000, rd_rs1, OPCODE_OP_IMM);
          3'b011: begin
            if (rd_rs1 == 5'd2) begin
              if (ci_addi16sp_imm != '0)
                instr_expanded_o = enc_i(ci_addi16sp_imm, 5'd2, 3'b000, 5'd2, OPCODE_OP_IMM);
            end else if (imm6 != '0) begin
              instr_expanded_o = {ci_lui_imm, rd_rs1, OPCODE_LUI};
            end else if (rd_rs1 inside {5'd1, 5'd3, 5'd5, 5'd7, 5'd9, 5'd11, 5'd13, 5'd15}) begin
              instr_expanded_o = enc_i(12'd0, 5'd0, 3'b000, 5'd0, OPCODE_OP_IMM);
            end
          end
          3'b100: begin
            unique case (cb_funct2)
              2'b00: instr_expanded_o =
                       enc_i({6'b000000, imm6}, rs1p_rdp, 3'b101, rs1p_rdp, OPCODE_OP_IMM);
              2'b01: instr_expanded_o =
                       enc_i({6'b010000, imm6}, rs1p_rdp, 3'b101, rs1p_rdp, OPCODE_OP_IMM);
              2'b10: instr_expanded_o = enc_i(ci_imm, rs1p_rdp, 3'b111, rs1p_rdp, OPCODE_OP_IMM);
              default: begin
                unique case ({funct6, ca_funct2})
                  {6'b100011, 2'b00}: instr_expanded_o =
                    enc_r(7'b0100000, rdp_rs2p, rs1p_rdp, 3'b000, rs1p_rdp, OPCODE_OP);
                  {6'b100011, 2'b01}: instr_expanded_o =
                    enc_r(7'b0000000, rdp_rs2p, rs1p_rdp, 3'b100, rs1p_rdp, OPCODE_OP);
                  {6'b100011, 2'b10}: instr_expanded_o =
                    enc_r(7'b0000000, rdp_rs2p, rs1p_rdp, 3'b110, rs1p_rdp, OPCODE_OP);
                  {6'b100011, 2'b11}: instr_expanded_o =
                    enc_r(7'b0000000, rdp_rs2p, rs1p_rdp, 3'b111, rs1p_rdp, OPCODE_OP);
                  {6'b100111, 2'b00}: instr_expanded_o =
                    enc_r(7'b0100000, rdp_rs2p, rs1p_rdp, 3'b000, rs1p_rdp, OPCODE_OP_32);
                  {6'b100111, 2'b01}: instr_expanded_o =
                    enc_r(7'b0000000, rdp_rs2p, rs1p_rdp, 3'b000, rs1p_rdp, OPCODE_OP_32);
                  {6'b100111, 2'b10}: instr_expanded_o =
                    enc_r(7'b0000001, rdp_rs2p, rs1p_rdp, 3'b000, rs1p_rdp, OPCODE_OP);
                  {6'b100111, 2'b11}: begin
                    unique case (cu_funct5)
                      5'b11000: instr_expanded_o =
                        enc_i(12'h0ff, rs1p_rdp, 3'b111, rs1p_rdp, OPCODE_OP_IMM);
                      5'b11001: instr_expanded_o =
                        enc_i(12'h604, rs1p_rdp, 3'b001, rs1p_rdp, OPCODE_OP_IMM);
                      5'b11010: instr_expanded_o =
                        enc_r(7'b0000100, 5'd0, rs1p_rdp, 3'b100, rs1p_rdp, OPCODE_OP_32);
                      5'b11011: instr_expanded_o =
                        enc_i(12'h605, rs1p_rdp, 3'b001, rs1p_rdp, OPCODE_OP_IMM);
                      5'b11100: instr_expanded_o =
                        enc_r(7'b0000100, 5'd0, rs1p_rdp, 3'b000, rs1p_rdp, OPCODE_OP_32);
                      5'b11101: instr_expanded_o =
                        enc_i(12'hfff, rs1p_rdp, 3'b100, rs1p_rdp, OPCODE_OP_IMM);
                      default: ;
                    endcase
                  end
                  default:            ;
                endcase
              end
            endcase
          end
          3'b101: instr_expanded_o = enc_j(cj_imm, 5'd0);
          3'b110: instr_expanded_o = enc_b(cb_imm, rs1p_rdp, 3'b000);
          default: instr_expanded_o = enc_b(cb_imm, rs1p_rdp, 3'b001);
        endcase
      end
      2'b10: begin
        unique case (funct3)
          3'b000: instr_expanded_o =
                    enc_i({6'b000000, imm6}, rd_rs1, 3'b001, rd_rs1, OPCODE_OP_IMM);
          3'b001: instr_expanded_o = enc_i(ci_d_imm, 5'd2, 3'b011, rd_rs1, OPCODE_LOAD_FP);
          3'b010: if (rd_rs1 != '0)
                    instr_expanded_o = enc_i(ci_w_imm, 5'd2, 3'b010, rd_rs1, OPCODE_LOAD);
          3'b011: if (rd_rs1 != '0)
                    instr_expanded_o = enc_i(ci_d_imm, 5'd2, 3'b011, rd_rs1, OPCODE_LOAD);
          3'b100: begin
            unique case (cr_funct4)
              4'b1000: begin
                if (rs2 != '0)
                  instr_expanded_o = enc_r(7'b0000000, rs2, 5'd0, 3'b000, rd_rs1, OPCODE_OP);
                else if (rd_rs1 != '0)
                  instr_expanded_o = enc_i(12'd0, rd_rs1, 3'b000, 5'd0, OPCODE_JALR);
              end
              4'b1001: begin
                if (rs2 != '0)
                  instr_expanded_o = enc_r(7'b0000000, rs2, rd_rs1, 3'b000, rd_rs1, OPCODE_OP);
                else if (rd_rs1 != '0)
                  instr_expanded_o = enc_i(12'd0, rd_rs1, 3'b000, 5'd1, OPCODE_JALR);
                else
                  instr_expanded_o = enc_i(12'd1, 5'd0, 3'b000, 5'd0, OPCODE_SYSTEM);
              end
              default: ;
            endcase
          end
          3'b101: instr_expanded_o = enc_s(css_d_imm, rs2, 5'd2, 3'b011, OPCODE_STORE_FP);
          3'b110: instr_expanded_o = enc_s(css_w_imm, rs2, 5'd2, 3'b010, OPCODE_STORE);
          default: instr_expanded_o = enc_s(css_d_imm, rs2, 5'd2, 3'b011, OPCODE_STORE);
        endcase
      end
      default: instr_expanded_o = instr_i;
    endcase
  end

endmodule

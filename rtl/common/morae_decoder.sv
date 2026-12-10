module morae_decoder
  import morae_pkg::*;
(
  input  instr_t instr_i,
  output ctrl_t  ctrl_o
);

  opcode_e    opcode;
  logic [2:0] funct3;
  logic [6:0] funct7;

  assign opcode = opcode_e'(instr_i[6:0]);
  assign funct3 = instr_i[14:12];
  assign funct7 = instr_i[31:25];

  xlen_t i_imm, s_imm, b_imm, u_imm, j_imm;

  assign i_imm = {{(XLEN-12){instr_i[31]}}, instr_i[31:20]};
  assign s_imm = {{(XLEN-12){instr_i[31]}}, instr_i[31:25], instr_i[11:7]};
  assign b_imm = {{(XLEN-12){instr_i[31]}}, instr_i[7], instr_i[30:25], instr_i[11:8], 1'b0};
  assign u_imm = {{(XLEN-32){instr_i[31]}}, instr_i[31:12], 12'b0};
  assign j_imm = {{(XLEN-20){instr_i[31]}}, instr_i[19:12], instr_i[20], instr_i[30:21], 1'b0};

  always_comb begin
    ctrl_o              = '0;
    ctrl_o.rs1          = instr_i[19:15];
    ctrl_o.rs2          = instr_i[24:20];
    ctrl_o.rd           = instr_i[11:7];
    ctrl_o.imm          = i_imm;
    ctrl_o.alu_a_sel    = ALU_A_RS1;
    ctrl_o.alu_b_sel    = ALU_B_IMM;
    ctrl_o.alu_op       = ALU_ADD;
    ctrl_o.branch_cond  = branch_cond_e'(funct3);
    ctrl_o.mem_width    = mem_width_e'(funct3[1:0]);
    ctrl_o.mem_unsigned = funct3[2];
    ctrl_o.rd_data_sel  = RD_DATA_ALU;

    unique case (opcode)
      OPCODE_OP: begin
        ctrl_o.alu_b_sel = ALU_B_RS2;
        ctrl_o.rd_write  = 1'b1;
        unique case ({funct7, funct3})
          {7'b0000000, 3'b000}: ctrl_o.alu_op = ALU_ADD;
          {7'b0100000, 3'b000}: ctrl_o.alu_op = ALU_SUB;
          {7'b0000000, 3'b001}: ctrl_o.alu_op = ALU_SLL;
          {7'b0000000, 3'b010}: ctrl_o.alu_op = ALU_SLT;
          {7'b0000000, 3'b011}: ctrl_o.alu_op = ALU_SLTU;
          {7'b0000000, 3'b100}: ctrl_o.alu_op = ALU_XOR;
          {7'b0000000, 3'b101}: ctrl_o.alu_op = ALU_SRL;
          {7'b0100000, 3'b101}: ctrl_o.alu_op = ALU_SRA;
          {7'b0000000, 3'b110}: ctrl_o.alu_op = ALU_OR;
          {7'b0000000, 3'b111}: ctrl_o.alu_op = ALU_AND;
          default:              ctrl_o.illegal_instr = 1'b1;
        endcase
      end
      OPCODE_OP_IMM: begin
        ctrl_o.rd_write = 1'b1;
        unique case (funct3)
          3'b000:  ctrl_o.alu_op = ALU_ADD;
          3'b001: begin
            ctrl_o.alu_op        = ALU_SLL;
            ctrl_o.illegal_instr = i_imm[11:6] != 6'b000000;
          end
          3'b010:  ctrl_o.alu_op = ALU_SLT;
          3'b011:  ctrl_o.alu_op = ALU_SLTU;
          3'b100:  ctrl_o.alu_op = ALU_XOR;
          3'b101: begin
            unique case (i_imm[11:6])
              6'b000000: ctrl_o.alu_op = ALU_SRL;
              6'b010000: ctrl_o.alu_op = ALU_SRA;
              default:   ctrl_o.illegal_instr = 1'b1;
            endcase
          end
          3'b110:  ctrl_o.alu_op = ALU_OR;
          default: ctrl_o.alu_op = ALU_AND;
        endcase
      end
      OPCODE_OP_32: begin
        ctrl_o.alu_b_sel = ALU_B_RS2;
        ctrl_o.alu_word  = 1'b1;
        ctrl_o.rd_write  = 1'b1;
        unique case ({funct7, funct3})
          {7'b0000000, 3'b000}: ctrl_o.alu_op = ALU_ADD;
          {7'b0100000, 3'b000}: ctrl_o.alu_op = ALU_SUB;
          {7'b0000000, 3'b001}: ctrl_o.alu_op = ALU_SLL;
          {7'b0000000, 3'b101}: ctrl_o.alu_op = ALU_SRL;
          {7'b0100000, 3'b101}: ctrl_o.alu_op = ALU_SRA;
          default:              ctrl_o.illegal_instr = 1'b1;
        endcase
      end
      OPCODE_OP_IMM_32: begin
        ctrl_o.alu_word = 1'b1;
        ctrl_o.rd_write = 1'b1;
        unique case (funct3)
          3'b000:  ctrl_o.alu_op = ALU_ADD;
          3'b001: begin
            ctrl_o.alu_op        = ALU_SLL;
            ctrl_o.illegal_instr = i_imm[11:5] != 7'b0000000;
          end
          3'b101: begin
            unique case (i_imm[11:5])
              7'b0000000: ctrl_o.alu_op = ALU_SRL;
              7'b0100000: ctrl_o.alu_op = ALU_SRA;
              default:    ctrl_o.illegal_instr = 1'b1;
            endcase
          end
          default: ctrl_o.illegal_instr = 1'b1;
        endcase
      end
      OPCODE_LUI: begin
        ctrl_o.imm       = u_imm;
        ctrl_o.alu_a_sel = ALU_A_ZERO;
        ctrl_o.rd_write  = 1'b1;
      end
      OPCODE_AUIPC: begin
        ctrl_o.imm       = u_imm;
        ctrl_o.alu_a_sel = ALU_A_PC;
        ctrl_o.rd_write  = 1'b1;
      end
      OPCODE_LOAD: begin
        ctrl_o.mem_read      = 1'b1;
        ctrl_o.rd_write      = 1'b1;
        ctrl_o.rd_data_sel   = RD_DATA_MEM;
        ctrl_o.illegal_instr = funct3 == 3'b111;
      end
      OPCODE_STORE: begin
        ctrl_o.imm           = s_imm;
        ctrl_o.mem_write     = 1'b1;
        ctrl_o.illegal_instr = funct3[2];
      end
      OPCODE_BRANCH: begin
        ctrl_o.imm           = b_imm;
        ctrl_o.alu_a_sel     = ALU_A_PC;
        ctrl_o.branch        = 1'b1;
        ctrl_o.illegal_instr = funct3[2:1] == 2'b01;
      end
      OPCODE_JAL: begin
        ctrl_o.imm         = j_imm;
        ctrl_o.alu_a_sel   = ALU_A_PC;
        ctrl_o.jump        = 1'b1;
        ctrl_o.rd_write    = 1'b1;
        ctrl_o.rd_data_sel = RD_DATA_PC_SEQ;
      end
      OPCODE_JALR: begin
        ctrl_o.jump          = 1'b1;
        ctrl_o.rd_write      = 1'b1;
        ctrl_o.rd_data_sel   = RD_DATA_PC_SEQ;
        ctrl_o.illegal_instr = funct3 != 3'b000;
      end
      OPCODE_MISC_MEM: begin
        ctrl_o.illegal_instr = funct3[2:1] != 2'b00;
      end
      default: ctrl_o.illegal_instr = 1'b1;
    endcase
  end

endmodule

module morae_decoder
  import morae_pkg::*;
#(
  parameter bit ExtA,
  parameter bit ExtZicsr
) (
  input  instr_t instr_i,
  output ctrl_t  ctrl_o
);

  localparam logic [11:0] FUNCT12_ECALL  = 12'h000;
  localparam logic [11:0] FUNCT12_EBREAK = 12'h001;
  localparam logic [11:0] FUNCT12_WFI    = 12'h105;
  localparam logic [11:0] FUNCT12_MRET   = 12'h302;

  opcode_e     opcode;
  logic [2:0]  funct3;
  logic [4:0]  funct5;
  logic [6:0]  funct7;
  logic [11:0] funct12;

  assign opcode  = opcode_e'(instr_i[6:0]);
  assign funct3  = instr_i[14:12];
  assign funct5  = instr_i[31:27];
  assign funct7  = instr_i[31:25];
  assign funct12 = instr_i[31:20];

  xlen_t i_imm, s_imm, b_imm, u_imm, j_imm, csr_uimm;

  assign i_imm = {{(XLEN-12){instr_i[31]}}, instr_i[31:20]};
  assign s_imm = {{(XLEN-12){instr_i[31]}}, instr_i[31:25], instr_i[11:7]};
  assign b_imm = {{(XLEN-12){instr_i[31]}}, instr_i[7], instr_i[30:25], instr_i[11:8], 1'b0};
  assign u_imm = {{(XLEN-32){instr_i[31]}}, instr_i[31:12], 12'b0};
  assign j_imm = {{(XLEN-20){instr_i[31]}}, instr_i[19:12], instr_i[20], instr_i[30:21], 1'b0};

  assign csr_uimm = {{(XLEN-5){1'b0}}, instr_i[19:15]};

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
    ctrl_o.csr_addr     = csr_addr_e'(funct12);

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
      OPCODE_AMO: begin
        ctrl_o.imm         = '0;
        ctrl_o.amo         = 1'b1;
        ctrl_o.mem_read    = 1'b1;
        ctrl_o.mem_write   = 1'b1;
        ctrl_o.rd_write    = 1'b1;
        ctrl_o.rd_data_sel = RD_DATA_MEM;
        unique case (funct5)
          5'b00010: begin
            ctrl_o.amo           = 1'b0;
            ctrl_o.lr            = 1'b1;
            ctrl_o.mem_write     = 1'b0;
            ctrl_o.illegal_instr = ctrl_o.rs2 != '0;
          end
          5'b00011: begin
            ctrl_o.amo         = 1'b0;
            ctrl_o.sc          = 1'b1;
            ctrl_o.mem_read    = 1'b0;
            ctrl_o.rd_data_sel = RD_DATA_SC;
          end
          5'b00001: ctrl_o.amo_op = AMO_OP_SWAP;
          5'b00000: ctrl_o.amo_op = AMO_OP_ADD;
          5'b00100: ctrl_o.amo_op = AMO_OP_XOR;
          5'b01100: ctrl_o.amo_op = AMO_OP_AND;
          5'b01000: ctrl_o.amo_op = AMO_OP_OR;
          5'b10000: ctrl_o.amo_op = AMO_OP_MIN;
          5'b10100: ctrl_o.amo_op = AMO_OP_MAX;
          5'b11000: ctrl_o.amo_op = AMO_OP_MINU;
          5'b11100: ctrl_o.amo_op = AMO_OP_MAXU;
          default:  ctrl_o.illegal_instr = 1'b1;
        endcase
        if (funct3 != 3'b010 && funct3 != 3'b011) ctrl_o.illegal_instr = 1'b1;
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
      OPCODE_SYSTEM: begin
        if (funct3 == 3'b000) begin
          unique case (funct12)
            FUNCT12_ECALL:  ctrl_o.ecall  = 1'b1;
            FUNCT12_EBREAK: ctrl_o.ebreak = 1'b1;
            FUNCT12_WFI:    ;
            FUNCT12_MRET:   ctrl_o.mret   = 1'b1;
            default:        ctrl_o.illegal_instr = 1'b1;
          endcase
          if (ctrl_o.rs1 != '0 || ctrl_o.rd != '0) ctrl_o.illegal_instr = 1'b1;
        end else begin
          ctrl_o.csr_access  = 1'b1;
          ctrl_o.rd_write    = 1'b1;
          ctrl_o.rd_data_sel = RD_DATA_CSR;
          ctrl_o.imm         = '0;
          unique case (funct3)
            3'b001: ctrl_o.csr_op = CSR_OP_WRITE;
            3'b010: ctrl_o.csr_op = (ctrl_o.rs1 == '0) ? CSR_OP_READ : CSR_OP_SET;
            3'b011: ctrl_o.csr_op = (ctrl_o.rs1 == '0) ? CSR_OP_READ : CSR_OP_CLEAR;
            3'b101: begin
              ctrl_o.csr_op    = CSR_OP_WRITE;
              ctrl_o.alu_a_sel = ALU_A_ZERO;
              ctrl_o.imm       = csr_uimm;
            end
            3'b110: begin
              ctrl_o.csr_op    = (ctrl_o.rs1 == '0) ? CSR_OP_READ : CSR_OP_SET;
              ctrl_o.alu_a_sel = ALU_A_ZERO;
              ctrl_o.imm       = csr_uimm;
            end
            3'b111: begin
              ctrl_o.csr_op    = (ctrl_o.rs1 == '0) ? CSR_OP_READ : CSR_OP_CLEAR;
              ctrl_o.alu_a_sel = ALU_A_ZERO;
              ctrl_o.imm       = csr_uimm;
            end
            default: ctrl_o.illegal_instr = 1'b1;
          endcase
        end
      end
      default: ctrl_o.illegal_instr = 1'b1;
    endcase

    if (!ExtA && (ctrl_o.lr || ctrl_o.sc || ctrl_o.amo)) ctrl_o.illegal_instr = 1'b1;
    if (!ExtZicsr && (ctrl_o.csr_access || ctrl_o.mret)) ctrl_o.illegal_instr = 1'b1;
  end

endmodule

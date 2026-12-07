module morae_decoder
  import morae_pkg::*;
(
  input  inst_t inst,
  output ctrl_t ctrl
);

  logic [2:0] funct3;
  logic [6:0] funct7;

  assign funct3 = inst[14:12];
  assign funct7 = inst[31:25];

  xlen_t imm_i, imm_s, imm_b, imm_u, imm_j;

  assign imm_i = {{(XLEN-12){inst[31]}}, inst[31:20]};
  assign imm_s = {{(XLEN-12){inst[31]}}, inst[31:25], inst[11:7]};
  assign imm_b = {{(XLEN-12){inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0};
  assign imm_u = {{(XLEN-32){inst[31]}}, inst[31:12], 12'b0};
  assign imm_j = {{(XLEN-20){inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0};

  function automatic alu_op_t alu_op_from_funct3(logic [2:0] f3, logic arith);
    unique case (f3)
      3'b000:  return arith ? ALU_SUB : ALU_ADD;
      3'b001:  return ALU_SLL;
      3'b010:  return ALU_SLT;
      3'b011:  return ALU_SLTU;
      3'b100:  return ALU_XOR;
      3'b101:  return arith ? ALU_SRA : ALU_SRL;
      3'b110:  return ALU_OR;
      default: return ALU_AND;
    endcase
  endfunction

  always_comb begin
    ctrl              = '0;
    ctrl.rs1          = inst[19:15];
    ctrl.rs2          = inst[24:20];
    ctrl.rd           = inst[11:7];
    ctrl.imm          = imm_i;
    ctrl.alu_a_sel    = A_RS1;
    ctrl.alu_b_sel    = B_IMM;
    ctrl.alu_op       = ALU_ADD;
    ctrl.br_cond      = br_cond_t'(funct3);
    ctrl.mem_size     = mem_size_t'(funct3[1:0]);
    ctrl.mem_unsigned = funct3[2];
    ctrl.wb_sel       = WB_ALU;

    unique case (inst[6:0])
      OPC_OP: begin
        ctrl.alu_b_sel = B_RS2;
        ctrl.alu_op    = alu_op_from_funct3(funct3, inst[30]);
        ctrl.rd_write  = 1'b1;
        ctrl.illegal   = !(funct7 == 7'b0000000 ||
                           (funct7 == 7'b0100000 && (funct3 == 3'b000 || funct3 == 3'b101)));
      end
      OPC_OP_IMM: begin
        ctrl.alu_op   = alu_op_from_funct3(funct3, funct3 == 3'b101 && inst[30]);
        ctrl.rd_write = 1'b1;
        unique case (funct3)
          3'b001:  ctrl.illegal = inst[31:26] != 6'b000000;
          3'b101:  ctrl.illegal = inst[31:26] != 6'b000000 && inst[31:26] != 6'b010000;
          default: ;
        endcase
      end
      OPC_OP_32: begin
        ctrl.alu_b_sel = B_RS2;
        ctrl.alu_op    = alu_op_from_funct3(funct3, inst[30]);
        ctrl.alu_word  = 1'b1;
        ctrl.rd_write  = 1'b1;
        unique case (funct3)
          3'b000, 3'b101: ctrl.illegal = funct7 != 7'b0000000 && funct7 != 7'b0100000;
          3'b001:         ctrl.illegal = funct7 != 7'b0000000;
          default:        ctrl.illegal = 1'b1;
        endcase
      end
      OPC_OP_IMM_32: begin
        ctrl.alu_op   = alu_op_from_funct3(funct3, funct3 == 3'b101 && inst[30]);
        ctrl.alu_word = 1'b1;
        ctrl.rd_write = 1'b1;
        unique case (funct3)
          3'b000:  ;
          3'b001:  ctrl.illegal = funct7 != 7'b0000000;
          3'b101:  ctrl.illegal = funct7 != 7'b0000000 && funct7 != 7'b0100000;
          default: ctrl.illegal = 1'b1;
        endcase
      end
      OPC_LUI: begin
        ctrl.imm       = imm_u;
        ctrl.alu_a_sel = A_ZERO;
        ctrl.rd_write  = 1'b1;
      end
      OPC_AUIPC: begin
        ctrl.imm       = imm_u;
        ctrl.alu_a_sel = A_PC;
        ctrl.rd_write  = 1'b1;
      end
      OPC_LOAD: begin
        ctrl.mem_read = 1'b1;
        ctrl.rd_write = 1'b1;
        ctrl.wb_sel   = WB_MEM;
        ctrl.illegal  = funct3 == 3'b111;
      end
      OPC_STORE: begin
        ctrl.imm       = imm_s;
        ctrl.mem_write = 1'b1;
        ctrl.illegal   = funct3[2];
      end
      OPC_BRANCH: begin
        ctrl.imm       = imm_b;
        ctrl.alu_a_sel = A_PC;
        ctrl.branch    = 1'b1;
        ctrl.illegal   = funct3[2:1] == 2'b01;
      end
      OPC_JAL: begin
        ctrl.imm       = imm_j;
        ctrl.alu_a_sel = A_PC;
        ctrl.jump      = 1'b1;
        ctrl.rd_write  = 1'b1;
        ctrl.wb_sel    = WB_PC_SEQ;
      end
      OPC_JALR: begin
        ctrl.jump     = 1'b1;
        ctrl.rd_write = 1'b1;
        ctrl.wb_sel   = WB_PC_SEQ;
        ctrl.illegal  = funct3 != 3'b000;
      end
      OPC_MISC_MEM: begin
        ctrl.illegal = funct3[2:1] != 2'b00;
      end
      default: ctrl.illegal = 1'b1;
    endcase
  end

endmodule

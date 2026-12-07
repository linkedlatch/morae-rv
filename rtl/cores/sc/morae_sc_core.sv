module morae_sc_core
  import morae_pkg::*;
#(
  parameter word_t RESET_PC = 64'h8000_0000
) (
  input  logic  clk,
  input  logic  rst_n,

  // imem_rdata is the aligned XLEN-bit word that contains the instruction.
  output word_t imem_addr,
  input  word_t imem_rdata,

  output word_t dmem_addr,
  output logic  dmem_re,
  output word_t dmem_wdata,
  output strb_t dmem_wstrb,
  input  word_t dmem_rdata,

  // No traps yet: the testbench stops when these are raised.
  output logic  exc_illegal,
  output logic  exc_misaligned
);

  localparam int OFF_W = $clog2(XLEN/8);

  word_t pc, pc_next, pc_next_seq, pc_target;
  inst_t inst;
  ctrl_t ctrl;

  word_t rs1_data, rs2_data, rd_data;
  word_t imm;
  word_t alu_a, alu_b, alu_y;
  word_t load_data;
  logic  branch_taken;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pc <= RESET_PC;
    else        pc <= pc_next;
  end

  assign imem_addr   = pc;
  // Each XLEN-bit word holds XLEN/32 instructions; pick one by pc[OFF_W-1:2].
  assign inst        = inst_t'(imem_rdata >> {pc[OFF_W-1:2], 5'b0});
  assign pc_next_seq = pc_seq(pc);

  morae_decoder u_decoder (
    .inst,
    .ctrl
  );

  morae_imm_gen u_imm_gen (
    .inst (inst[31:7]),
    .sel  (ctrl.imm_sel),
    .imm
  );

  morae_regfile u_regfile (
    .clk,
    .rs1_addr (ctrl.rs1),
    .rs2_addr (ctrl.rs2),
    .rs1_data,
    .rs2_data,
    .rd_write (ctrl.rd_write),
    .rd_addr  (ctrl.rd),
    .rd_data
  );

  always_comb begin
    unique case (ctrl.a_sel)
      A_PC:    alu_a = pc;
      A_ZERO:  alu_a = '0;
      default: alu_a = rs1_data;
    endcase
  end

  assign alu_b = (ctrl.b_sel == B_IMM) ? imm : rs2_data;

  morae_alu u_alu (
    .a  (alu_a),
    .b  (alu_b),
    .op (ctrl.alu_op),
    .w  (ctrl.alu_w),
    .y  (alu_y)
  );

  morae_branch_unit u_branch_unit (
    .a     (rs1_data),
    .b     (rs2_data),
    .cond  (ctrl.br_cond),
    .taken (branch_taken)
  );

  assign pc_target = pc + imm;

  always_comb begin
    unique case (ctrl.jump)
      JUMP_JAL:    pc_next = pc_target;
      JUMP_JALR:   pc_next = {alu_y[XLEN-1:1], 1'b0};
      JUMP_BRANCH: pc_next = branch_taken ? pc_target : pc_next_seq;
      default:     pc_next = pc_next_seq;
    endcase
  end

  morae_lsu u_lsu (
    .addr         (alu_y),
    .size         (ctrl.mem_size),
    .mem_unsigned (ctrl.mem_unsigned),
    .mem_read     (ctrl.mem_read),
    .mem_write    (ctrl.mem_write),
    .store_data   (rs2_data),
    .load_data,
    .misaligned   (exc_misaligned),
    .dmem_addr,
    .dmem_re,
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata
  );

  always_comb begin
    unique case (ctrl.wb_sel)
      WB_MEM:    rd_data = load_data;
      WB_PC_SEQ: rd_data = pc_next_seq;
      default:   rd_data = alu_y;
    endcase
  end

  assign exc_illegal = ctrl.illegal;

endmodule

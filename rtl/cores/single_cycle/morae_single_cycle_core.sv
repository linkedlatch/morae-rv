module morae_single_cycle_core
  import morae_pkg::*;
#(
  parameter xlen_t RESET_PC
) (
  input  logic  clk,
  input  logic  rst_n,

  output xlen_t imem_addr,
  input  inst_t imem_rdata,

  output xlen_t dmem_addr,
  output logic  dmem_re,
  output xlen_t dmem_wdata,
  output strb_t dmem_wstrb,
  input  xlen_t dmem_rdata,

  output logic  exc_illegal,
  output logic  exc_mem_misaligned,

  output commit_t commit [1]
);

  xlen_t pc, pc_next, pc_next_seq;
  inst_t inst, inst_exp;
  logic  compressed;
  ctrl_t ctrl;

  xlen_t rs1_data, rs2_data, rd_data;
  xlen_t alu_a, alu_b, alu_y;
  xlen_t load_data;
  strb_t mem_rmask;
  logic  branch_taken;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pc <= RESET_PC;
    else        pc <= pc_next;
  end

  assign imem_addr   = pc;
  assign inst        = imem_rdata;
  assign pc_next_seq = pc + (compressed ? 2 : 4);

  morae_rvc_expand u_rvc_expand (
    .inst,
    .inst_exp,
    .compressed
  );

  morae_decoder u_decoder (
    .inst (inst_exp),
    .ctrl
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
    unique case (ctrl.alu_a_sel)
      A_RS1:   alu_a = rs1_data;
      A_PC:    alu_a = pc;
      A_ZERO:  alu_a = '0;
      default: alu_a = 'x;
    endcase
  end

  assign alu_b = (ctrl.alu_b_sel == B_IMM) ? ctrl.imm : rs2_data;

  morae_alu u_alu (
    .a    (alu_a),
    .b    (alu_b),
    .op   (ctrl.alu_op),
    .word (ctrl.alu_word),
    .y    (alu_y)
  );

  morae_branch_unit u_branch_unit (
    .a     (rs1_data),
    .b     (rs2_data),
    .cond  (ctrl.br_cond),
    .taken (branch_taken)
  );

  assign pc_next = (ctrl.jump || (ctrl.branch && branch_taken))
                 ? {alu_y[XLEN-1:1], 1'b0} : pc_next_seq;

  morae_lsu u_lsu (
    .addr         (alu_y),
    .mem_size     (ctrl.mem_size),
    .mem_unsigned (ctrl.mem_unsigned),
    .mem_read     (ctrl.mem_read),
    .mem_write    (ctrl.mem_write),
    .store_data   (rs2_data),
    .load_data,
    .misaligned   (exc_mem_misaligned),
    .rmask        (mem_rmask),
    .dmem_addr,
    .dmem_re,
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata
  );

  always_comb begin
    unique case (ctrl.wb_sel)
      WB_ALU:    rd_data = alu_y;
      WB_MEM:    rd_data = load_data;
      WB_PC_SEQ: rd_data = pc_next_seq;
      default:   rd_data = 'x;
    endcase
  end

  assign exc_illegal = ctrl.illegal;

  always_comb begin
    commit[0]           = '0;
    commit[0].valid     = 1'b1;
    commit[0].pc_rdata  = pc;
    commit[0].insn      = compressed ? inst_t'(inst[15:0]) : inst;
    if (ctrl.rd_write && ctrl.rd != '0) begin
      commit[0].rd_addr  = ctrl.rd;
      commit[0].rd_wdata = rd_data;
    end
    if (ctrl.mem_read || ctrl.mem_write) commit[0].mem_addr = dmem_addr;
    commit[0].mem_rmask = mem_rmask;
    commit[0].mem_wmask = dmem_wstrb;
    if (ctrl.mem_write) commit[0].mem_wdata = dmem_wdata;
  end

endmodule

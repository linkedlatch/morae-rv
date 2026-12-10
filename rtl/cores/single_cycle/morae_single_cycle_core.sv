module morae_single_cycle_core
  import morae_pkg::*;
#(
  parameter xlen_t ResetVector,
  parameter bit    ExtC
) (
  input  logic   clk_i,
  input  logic   rst_ni,

  output xlen_t  imem_addr_o,
  input  instr_t imem_rdata_i,

  output xlen_t  dmem_addr_o,
  output logic   dmem_re_o,
  output xlen_t  dmem_wdata_o,
  output strb_t  dmem_wstrb_o,
  input  xlen_t  dmem_rdata_i,

`ifdef RVFI
  output rvfi_t  rvfi [1],
`endif

  output logic   exc_instr_misaligned_o,
  output logic   exc_illegal_instr_o,
  output logic   exc_load_misaligned_o,
  output logic   exc_store_misaligned_o
);

  xlen_t  pc_q, pc_d, pc_next_seq, pc_target;
  instr_t instr, instr_expanded;
  logic   compressed;
  ctrl_t  ctrl;

  xlen_t  rs1_data, rs2_data, rd_data;
  xlen_t  alu_operand_a, alu_operand_b, alu_result;
  xlen_t  load_data;
  logic   branch_taken, pc_target_taken;
`ifdef RVFI
  strb_t  mem_rmask;
`endif

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) pc_q <= ResetVector;
    else         pc_q <= pc_d;
  end

  assign imem_addr_o = pc_q;
  assign instr       = imem_rdata_i;
  assign pc_next_seq = pc_q + (compressed ? 2 : 4);

  if (ExtC) begin : gen_rvc_expander
    morae_rvc_expander u_rvc_expander (
      .instr_i          (instr),
      .instr_expanded_o (instr_expanded),
      .compressed_o     (compressed)
    );
  end else begin : gen_no_rvc_expander
    assign instr_expanded = instr;
    assign compressed     = 1'b0;
  end

  morae_decoder u_decoder (
    .instr_i (instr_expanded),
    .ctrl_o  (ctrl)
  );

  morae_regfile u_regfile (
    .clk_i,
    .rs1_addr_i (ctrl.rs1),
    .rs2_addr_i (ctrl.rs2),
    .rs1_data_o (rs1_data),
    .rs2_data_o (rs2_data),
    .rd_write_i (ctrl.rd_write),
    .rd_addr_i  (ctrl.rd),
    .rd_data_i  (rd_data)
  );

  always_comb begin
    unique case (ctrl.alu_a_sel)
      ALU_A_RS1:  alu_operand_a = rs1_data;
      ALU_A_PC:   alu_operand_a = pc_q;
      ALU_A_ZERO: alu_operand_a = '0;
      default:    alu_operand_a = '0;
    endcase
  end

  assign alu_operand_b = (ctrl.alu_b_sel == ALU_B_IMM) ? ctrl.imm : rs2_data;

  morae_alu u_alu (
    .operand_a_i (alu_operand_a),
    .operand_b_i (alu_operand_b),
    .op_i        (ctrl.alu_op),
    .word_i      (ctrl.alu_word),
    .result_o    (alu_result)
  );

  morae_branch_unit u_branch_unit (
    .operand_a_i (rs1_data),
    .operand_b_i (rs2_data),
    .cond_i      (ctrl.branch_cond),
    .taken_o     (branch_taken)
  );

  assign pc_target       = {alu_result[XLEN-1:1], 1'b0};
  assign pc_target_taken = ctrl.jump || (ctrl.branch && branch_taken);
  assign pc_d            = pc_target_taken ? pc_target : pc_next_seq;

  morae_lsu u_lsu (
    .addr_i             (alu_result),
    .mem_width_i        (ctrl.mem_width),
    .mem_unsigned_i     (ctrl.mem_unsigned),
    .mem_read_i         (ctrl.mem_read),
    .mem_write_i        (ctrl.mem_write),
    .store_data_i       (rs2_data),
    .load_data_o        (load_data),
    .load_misaligned_o  (exc_load_misaligned_o),
    .store_misaligned_o (exc_store_misaligned_o),
`ifdef RVFI
    .mem_rmask_o        (mem_rmask),
`endif
    .dmem_addr_o,
    .dmem_re_o,
    .dmem_wdata_o,
    .dmem_wstrb_o,
    .dmem_rdata_i
  );

  always_comb begin
    unique case (ctrl.rd_data_sel)
      RD_DATA_ALU:    rd_data = alu_result;
      RD_DATA_MEM:    rd_data = load_data;
      RD_DATA_PC_SEQ: rd_data = pc_next_seq;
      default:        rd_data = '0;
    endcase
  end

  assign exc_instr_misaligned_o = !ExtC && pc_target_taken && pc_target[1];
  assign exc_illegal_instr_o    = ctrl.illegal_instr;

`ifdef RVFI
  always_comb begin
    rvfi[0]          = '0;
    rvfi[0].valid    = 1'b1;
    rvfi[0].pc_rdata = pc_q;
    rvfi[0].insn     = compressed ? instr_t'(instr[15:0]) : instr;
    if (ctrl.rd_write && ctrl.rd != '0) begin
      rvfi[0].rd_addr  = ctrl.rd;
      rvfi[0].rd_wdata = rd_data;
    end
    if (ctrl.mem_read || ctrl.mem_write) rvfi[0].mem_addr = dmem_addr_o;
    rvfi[0].mem_rmask = mem_rmask;
    rvfi[0].mem_wmask = dmem_wstrb_o;
    if (ctrl.mem_write) rvfi[0].mem_wdata = dmem_wdata_o;
  end
`endif

endmodule

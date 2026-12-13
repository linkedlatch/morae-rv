module morae_single_cycle_core
  import morae_pkg::*;
#(
  parameter xlen_t ResetVector,
  parameter xlen_t HartId,
  parameter bit    ExtA,
  parameter bit    ExtB,
  parameter bit    ExtC,
  parameter bit    ExtZicsr
) (
  input  logic   clk_i,
  input  logic   rst_ni,

  output xlen_t  imem_addr_o,
  input  instr_t imem_rdata_i,
  input  logic   imem_fault_i,

  output xlen_t  dmem_addr_o,
  output logic   dmem_re_o,
  output xlen_t  dmem_wdata_o,
  output strb_t  dmem_wstrb_o,
  input  xlen_t  dmem_rdata_i,
  input  logic   dmem_fault_i,

  input  xlen_t  mtime_i,

`ifdef RVFI
  output rvfi_t  rvfi [1],
`endif

  output logic   exc_instr_misaligned_o,
  output logic   exc_illegal_instr_o,
  output logic   exc_load_misaligned_o,
  output logic   exc_store_misaligned_o
);

  xlen_t  pc_q, pc_d, pc_next_seq, pc_target;
  instr_t instr, instr_expanded, instr_bits;
  logic   compressed;
  ctrl_t  ctrl;

  xlen_t  rs1_data, rs2_data, rd_data;
  xlen_t  alu_operand_a, alu_operand_b, alu_result;
  xlen_t  load_data, store_data;
  logic   load_re;
  strb_t  store_strb;
  logic   sc_success;
  logic   branch_taken, pc_target_taken;

  xlen_t  csr_rdata, mtvec_base, mepc;
  logic   csr_illegal;
  exc_t   exc;
  logic   trap;
`ifdef RVFI
  strb_t     mem_rmask;
  logic      rvfi_csr_write;
  csr_addr_e rvfi_csr_addr;
  xlen_t     rvfi_csr_wdata;
`endif

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) pc_q <= ResetVector;
    else         pc_q <= pc_d;
  end

  assign imem_addr_o = pc_q;
  assign instr       = imem_rdata_i;
  assign pc_next_seq = pc_q + (compressed ? 2 : 4);
  assign instr_bits  = compressed ? instr_t'(instr[15:0]) : instr;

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

  morae_decoder #(
    .ExtA     (ExtA),
    .ExtB     (ExtB),
    .ExtZicsr (ExtZicsr)
  ) u_decoder (
    .instr_i (instr_expanded),
    .ctrl_o  (ctrl)
  );

  morae_regfile u_regfile (
    .clk_i,
    .rs1_addr_i (ctrl.rs1),
    .rs2_addr_i (ctrl.rs2),
    .rs1_data_o (rs1_data),
    .rs2_data_o (rs2_data),
    .rd_write_i (ctrl.rd_write && !trap),
    .rd_addr_i  (ctrl.rd),
    .rd_data_i  (rd_data)
  );

  always_comb begin
    unique case (ctrl.alu_a_sel)
      ALU_A_RS1:  alu_operand_a = rs1_data;
      ALU_A_PC:   alu_operand_a = pc_q;
      ALU_A_ZERO: alu_operand_a = '0;
      ALU_A_IMM:  alu_operand_a = ctrl.imm;
      default:    alu_operand_a = '0;
    endcase
  end

  assign alu_operand_b = (ctrl.alu_b_sel == ALU_B_IMM) ? ctrl.imm : rs2_data;

  morae_alu #(
    .ExtB (ExtB)
  ) u_alu (
    .operand_a_i    (alu_operand_a),
    .operand_b_i    (alu_operand_b),
    .op_i           (ctrl.alu_op),
    .word_i         (ctrl.alu_word),
    .uw_i           (ctrl.alu_uw),
    .branch_cond_i  (ctrl.branch_cond),
    .result_o       (alu_result),
    .branch_taken_o (branch_taken)
  );

  morae_branch_target u_branch_target (
    .pc_i       (pc_q),
    .rs1_data_i (rs1_data),
    .imm_i      (ctrl.imm),
    .jalr_i     (ctrl.jalr),
    .target_o   (pc_target)
  );

  assign pc_target_taken = ctrl.jump || (ctrl.branch && branch_taken);

  always_comb begin
    if (trap)                 pc_d = mtvec_base;
    else if (ctrl.mret)       pc_d = mepc;
    else if (pc_target_taken) pc_d = pc_target;
    else                      pc_d = pc_next_seq;
  end

  morae_lsu u_lsu (
    .addr_i             (alu_result),
    .mem_width_i        (ctrl.mem_width),
    .mem_unsigned_i     (ctrl.mem_unsigned),
    .mem_read_i         (ctrl.mem_read),
    .mem_write_i        (ctrl.mem_write),
    .store_data_i       (store_data),
    .load_data_o        (load_data),
    .load_misaligned_o  (exc_load_misaligned_o),
    .store_misaligned_o (exc_store_misaligned_o),
`ifdef RVFI
    .mem_rmask_o        (mem_rmask),
`endif
    .dmem_addr_o,
    .dmem_re_o          (load_re),
    .dmem_wdata_o,
    .dmem_wstrb_o       (store_strb),
    .dmem_rdata_i
  );

  assign dmem_re_o    = load_re && !trap;
  assign dmem_wstrb_o = (trap || (ctrl.sc && !sc_success)) ? '0 : store_strb;

  if (ExtA) begin : gen_amo
    xlen_t amo_result;
    logic  reservation_valid_q;
    xlen_t reservation_addr_q;

    morae_amo_alu u_amo_alu (
      .operand_a_i (load_data),
      .operand_b_i (rs2_data),
      .op_i        (ctrl.amo_op),
      .word_i      (ctrl.mem_width == MEM_W),
      .result_o    (amo_result)
    );

    always_ff @(posedge clk_i or negedge rst_ni) begin
      if (!rst_ni)              reservation_valid_q <= 1'b0;
      else if (trap || ctrl.sc) reservation_valid_q <= 1'b0;
      else if (ctrl.lr)         reservation_valid_q <= 1'b1;
    end

    always_ff @(posedge clk_i) begin
      if (ctrl.lr && !trap) reservation_addr_q <= dmem_addr_o;
    end

    assign store_data = ctrl.amo ? amo_result : rs2_data;
    assign sc_success = reservation_valid_q && reservation_addr_q == dmem_addr_o;
  end else begin : gen_no_amo
    assign store_data = rs2_data;
    assign sc_success = 1'b0;

    logic unused_amo_ctrl;
    assign unused_amo_ctrl = ^{ctrl.lr, ctrl.amo, ctrl.amo_op};
  end

  always_comb begin
    unique case (ctrl.rd_data_sel)
      RD_DATA_ALU:    rd_data = alu_result;
      RD_DATA_MEM:    rd_data = load_data;
      RD_DATA_PC_SEQ: rd_data = pc_next_seq;
      RD_DATA_CSR:    rd_data = csr_rdata;
      RD_DATA_SC:     rd_data = xlen_t'(!sc_success);
      default:        rd_data = '0;
    endcase
  end

  assign exc_instr_misaligned_o = !ExtC && pc_target_taken && pc_target[1];
  assign exc_illegal_instr_o    = ctrl.illegal_instr || csr_illegal;

  always_comb begin
    exc = '0;
    if (imem_fault_i) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_INSTR_ACCESS_FAULT, tval: pc_q};
    end else if (exc_illegal_instr_o) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_ILLEGAL_INSTR, tval: xlen_t'(instr_bits)};
    end else if (exc_instr_misaligned_o) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_INSTR_MISALIGNED, tval: pc_target};
    end else if (ctrl.ecall) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_ECALL_M, tval: '0};
    end else if (ctrl.ebreak) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_BREAKPOINT, tval: pc_q};
    end else if (exc_load_misaligned_o) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_LOAD_MISALIGNED, tval: dmem_addr_o};
    end else if (exc_store_misaligned_o) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_STORE_MISALIGNED, tval: dmem_addr_o};
    end else if ((ctrl.mem_write || ctrl.cbo) && dmem_fault_i) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_STORE_ACCESS_FAULT, tval: dmem_addr_o};
    end else if (ctrl.mem_read && dmem_fault_i) begin
      exc = '{valid: 1'b1, cause: EXC_CAUSE_LOAD_ACCESS_FAULT, tval: dmem_addr_o};
    end
  end

  if (ExtZicsr) begin : gen_csr_file
    morae_csr_file #(
      .ExtA   (ExtA),
      .ExtB   (ExtB),
      .ExtC   (ExtC),
      .HartId (HartId)
    ) u_csr_file (
      .clk_i,
      .rst_ni,
      .csr_access_i     (ctrl.csr_access),
      .csr_op_i         (ctrl.csr_op),
      .csr_addr_i       (ctrl.csr_addr),
      .csr_operand_i    (alu_operand_a),
      .csr_rdata_o      (csr_rdata),
      .csr_illegal_o    (csr_illegal),
`ifdef RVFI
      .rvfi_csr_write_o (rvfi_csr_write),
      .rvfi_csr_addr_o  (rvfi_csr_addr),
      .rvfi_csr_wdata_o (rvfi_csr_wdata),
`endif
      .pc_i             (pc_q),
      .exc_i            (exc),
      .mret_i           (ctrl.mret),
      .instr_retired_i  (!trap),
      .mtime_i,
      .mtvec_base_o     (mtvec_base),
      .mepc_o           (mepc)
    );

    assign trap = exc.valid;
  end else begin : gen_no_csr_file
    assign csr_rdata   = '0;
    assign csr_illegal = 1'b0;
    assign mtvec_base  = '0;
    assign mepc        = '0;
    assign trap        = 1'b0;
`ifdef RVFI
    assign rvfi_csr_write = 1'b0;
    assign rvfi_csr_addr  = csr_addr_e'('0);
    assign rvfi_csr_wdata = '0;
`endif

    logic unused_csr_file_inputs;
    assign unused_csr_file_inputs = ^{ctrl.csr_access, ctrl.csr_op, ctrl.csr_addr, exc, mtime_i};
  end

`ifdef RVFI
  always_comb begin
    rvfi[0]          = '0;
    rvfi[0].valid    = 1'b1;
    rvfi[0].trap     = trap;
    rvfi[0].pc_rdata = pc_q;
    rvfi[0].insn     = instr_bits;
    if (!trap) begin
      if (ctrl.rd_write && ctrl.rd != '0) begin
        rvfi[0].rd_addr  = ctrl.rd;
        rvfi[0].rd_wdata = rd_data;
      end
      if (ctrl.mem_read || ctrl.mem_write) rvfi[0].mem_addr = dmem_addr_o;
      rvfi[0].mem_rmask = mem_rmask;
      rvfi[0].mem_wmask = dmem_wstrb_o;
      if (ctrl.mem_write) rvfi[0].mem_wdata = dmem_wdata_o;
      rvfi[0].csr_write = rvfi_csr_write;
      rvfi[0].csr_addr  = rvfi_csr_addr;
      rvfi[0].csr_wdata = rvfi_csr_wdata;
    end
  end
`endif

endmodule

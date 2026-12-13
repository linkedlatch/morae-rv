package morae_pkg;

  localparam int XLEN          = 64;
  localparam int BYTE_OFFSET_W = $clog2(XLEN/8);

  typedef logic [XLEN-1:0]   xlen_t;
  typedef logic [XLEN/8-1:0] strb_t;
  typedef logic [31:0]       instr_t;
  typedef logic [4:0]        reg_addr_t;

  function automatic xlen_t sext32(logic [31:0] x);
    return {{(XLEN-32){x[31]}}, x};
  endfunction

  function automatic xlen_t zext32(logic [31:0] x);
    return {{(XLEN-32){1'b0}}, x};
  endfunction

  typedef enum logic [6:0] {
    OPCODE_LOAD      = 7'b0000011,
    OPCODE_LOAD_FP   = 7'b0000111,
    OPCODE_MISC_MEM  = 7'b0001111,
    OPCODE_OP_IMM    = 7'b0010011,
    OPCODE_AUIPC     = 7'b0010111,
    OPCODE_OP_IMM_32 = 7'b0011011,
    OPCODE_STORE     = 7'b0100011,
    OPCODE_STORE_FP  = 7'b0100111,
    OPCODE_AMO       = 7'b0101111,
    OPCODE_OP        = 7'b0110011,
    OPCODE_LUI       = 7'b0110111,
    OPCODE_OP_32     = 7'b0111011,
    OPCODE_BRANCH    = 7'b1100011,
    OPCODE_JALR      = 7'b1100111,
    OPCODE_JAL       = 7'b1101111,
    OPCODE_SYSTEM    = 7'b1110011
  } opcode_e;

  typedef enum logic [1:0] {
    ALU_A_RS1,
    ALU_A_PC,
    ALU_A_ZERO,
    ALU_A_IMM
  } alu_a_sel_e;

  typedef enum logic {
    ALU_B_RS2,
    ALU_B_IMM
  } alu_b_sel_e;

  typedef enum logic [5:0] {
    ALU_ADD,
    ALU_SUB,
    ALU_SLL,
    ALU_SLT,
    ALU_SLTU,
    ALU_XOR,
    ALU_SRL,
    ALU_SRA,
    ALU_OR,
    ALU_AND,
    ALU_SH1ADD,
    ALU_SH2ADD,
    ALU_SH3ADD,
    ALU_ANDN,
    ALU_ORN,
    ALU_XNOR,
    ALU_CLZ,
    ALU_CTZ,
    ALU_CPOP,
    ALU_MAX,
    ALU_MAXU,
    ALU_MIN,
    ALU_MINU,
    ALU_SEXT_B,
    ALU_SEXT_H,
    ALU_ZEXT_H,
    ALU_ROL,
    ALU_ROR,
    ALU_ORC_B,
    ALU_REV8,
    ALU_BCLR,
    ALU_BEXT,
    ALU_BINV,
    ALU_BSET,
    ALU_CZERO_EQZ,
    ALU_CZERO_NEZ
  } alu_op_e;

  typedef enum logic [2:0] {
    BRANCH_EQ  = 3'b000,
    BRANCH_NE  = 3'b001,
    BRANCH_LT  = 3'b100,
    BRANCH_GE  = 3'b101,
    BRANCH_LTU = 3'b110,
    BRANCH_GEU = 3'b111
  } branch_cond_e;

  typedef enum logic [1:0] {
    MEM_B = 2'b00,
    MEM_H = 2'b01,
    MEM_W = 2'b10,
    MEM_D = 2'b11
  } mem_width_e;

  typedef enum logic [2:0] {
    RD_DATA_ALU,
    RD_DATA_MEM,
    RD_DATA_PC_SEQ,
    RD_DATA_CSR,
    RD_DATA_SC
  } rd_data_sel_e;

  typedef enum logic [3:0] {
    AMO_OP_SWAP,
    AMO_OP_ADD,
    AMO_OP_XOR,
    AMO_OP_AND,
    AMO_OP_OR,
    AMO_OP_MIN,
    AMO_OP_MAX,
    AMO_OP_MINU,
    AMO_OP_MAXU
  } amo_op_e;

  typedef enum logic [1:0] {
    CSR_OP_READ,
    CSR_OP_WRITE,
    CSR_OP_SET,
    CSR_OP_CLEAR
  } csr_op_e;

  typedef enum logic [11:0] {
    CSR_MSTATUS       = 12'h300,
    CSR_MISA          = 12'h301,
    CSR_MIE           = 12'h304,
    CSR_MTVEC         = 12'h305,
    CSR_MCOUNTINHIBIT = 12'h320,
    CSR_MHPMEVENT3    = 12'h323,
    CSR_MHPMEVENT31   = 12'h33f,
    CSR_MSCRATCH      = 12'h340,
    CSR_MEPC          = 12'h341,
    CSR_MCAUSE        = 12'h342,
    CSR_MTVAL         = 12'h343,
    CSR_MIP           = 12'h344,
    CSR_MCYCLE        = 12'hb00,
    CSR_MINSTRET      = 12'hb02,
    CSR_MHPMCOUNTER3  = 12'hb03,
    CSR_MHPMCOUNTER31 = 12'hb1f,
    CSR_CYCLE         = 12'hc00,
    CSR_TIME          = 12'hc01,
    CSR_INSTRET       = 12'hc02,
    CSR_HPMCOUNTER3   = 12'hc03,
    CSR_HPMCOUNTER31  = 12'hc1f,
    CSR_MVENDORID     = 12'hf11,
    CSR_MARCHID       = 12'hf12,
    CSR_MIMPID        = 12'hf13,
    CSR_MHARTID       = 12'hf14,
    CSR_MCONFIGPTR    = 12'hf15
  } csr_addr_e;

  typedef enum logic [3:0] {
    EXC_CAUSE_INSTR_MISALIGNED   = 4'd0,
    EXC_CAUSE_INSTR_ACCESS_FAULT = 4'd1,
    EXC_CAUSE_ILLEGAL_INSTR      = 4'd2,
    EXC_CAUSE_BREAKPOINT         = 4'd3,
    EXC_CAUSE_LOAD_MISALIGNED    = 4'd4,
    EXC_CAUSE_LOAD_ACCESS_FAULT  = 4'd5,
    EXC_CAUSE_STORE_MISALIGNED   = 4'd6,
    EXC_CAUSE_STORE_ACCESS_FAULT = 4'd7,
    EXC_CAUSE_ECALL_M            = 4'd11
  } exc_cause_e;

  typedef struct packed {
    logic       valid;
    exc_cause_e cause;
    xlen_t      tval;
  } exc_t;

  typedef struct packed {
    reg_addr_t    rs1;
    reg_addr_t    rs2;
    reg_addr_t    rd;
    xlen_t        imm;
    alu_a_sel_e   alu_a_sel;
    alu_b_sel_e   alu_b_sel;
    alu_op_e      alu_op;
    logic         alu_word;
    logic         alu_uw;
    branch_cond_e branch_cond;
    logic         branch;
    logic         jump;
    logic         jalr;
    logic         mem_read;
    logic         mem_write;
    mem_width_e   mem_width;
    logic         mem_unsigned;
    logic         lr;
    logic         sc;
    logic         amo;
    amo_op_e      amo_op;
    logic         cbo;
    logic         rd_write;
    rd_data_sel_e rd_data_sel;
    logic         csr_access;
    csr_op_e      csr_op;
    csr_addr_e    csr_addr;
    logic         ecall;
    logic         ebreak;
    logic         mret;
    logic         illegal_instr;
  } ctrl_t;

  typedef struct packed {
    logic      valid;
    logic      trap;
    xlen_t     pc_rdata;
    instr_t    insn;
    reg_addr_t rd_addr;
    xlen_t     rd_wdata;
    xlen_t     mem_addr;
    strb_t     mem_rmask;
    strb_t     mem_wmask;
    xlen_t     mem_wdata;
    logic      csr_write;
    csr_addr_e csr_addr;
    xlen_t     csr_wdata;
  } rvfi_t;

endpackage

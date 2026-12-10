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
    ALU_A_ZERO
  } alu_a_sel_e;

  typedef enum logic {
    ALU_B_RS2,
    ALU_B_IMM
  } alu_b_sel_e;

  typedef enum logic [3:0] {
    ALU_ADD,
    ALU_SUB,
    ALU_SLL,
    ALU_SLT,
    ALU_SLTU,
    ALU_XOR,
    ALU_SRL,
    ALU_SRA,
    ALU_OR,
    ALU_AND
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

  typedef enum logic [1:0] {
    RD_DATA_ALU,
    RD_DATA_MEM,
    RD_DATA_PC_SEQ
  } rd_data_sel_e;

  typedef struct packed {
    reg_addr_t    rs1;
    reg_addr_t    rs2;
    reg_addr_t    rd;
    xlen_t        imm;
    alu_a_sel_e   alu_a_sel;
    alu_b_sel_e   alu_b_sel;
    alu_op_e      alu_op;
    logic         alu_word;
    branch_cond_e branch_cond;
    logic         branch;
    logic         jump;
    logic         mem_read;
    logic         mem_write;
    mem_width_e   mem_width;
    logic         mem_unsigned;
    logic         rd_write;
    rd_data_sel_e rd_data_sel;
    logic         illegal_instr;
  } ctrl_t;

  typedef struct packed {
    logic      valid;
    xlen_t     pc_rdata;
    instr_t    insn;
    reg_addr_t rd_addr;
    xlen_t     rd_wdata;
    xlen_t     mem_addr;
    strb_t     mem_rmask;
    strb_t     mem_wmask;
    xlen_t     mem_wdata;
  } rvfi_t;

endpackage

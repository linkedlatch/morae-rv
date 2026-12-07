package morae_pkg;

  localparam int XLEN = 64;
  typedef logic [XLEN-1:0]   word_t;
  typedef logic [XLEN/8-1:0] strb_t;
  typedef logic [31:0]       inst_t;
  typedef logic [4:0]        reg_addr_t;

  function automatic word_t sext32(logic [31:0] x);
    return {{(XLEN-32){x[31]}}, x};
  endfunction

  function automatic word_t zext32(logic [31:0] x);
    return {{(XLEN-32){1'b0}}, x};
  endfunction

  // The next sequential PC is computed only here (the C extension will change it).
  function automatic word_t pc_seq(word_t pc);
    return pc + 4;
  endfunction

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
  } alu_op_t;

  typedef enum logic [6:0] {
    OPC_LOAD      = 7'b0000011,
    OPC_MISC_MEM  = 7'b0001111,
    OPC_OP_IMM    = 7'b0010011,
    OPC_AUIPC     = 7'b0010111,
    OPC_OP_IMM_32 = 7'b0011011,
    OPC_STORE     = 7'b0100011,
    OPC_OP        = 7'b0110011,
    OPC_LUI       = 7'b0110111,
    OPC_OP_32     = 7'b0111011,
    OPC_BRANCH    = 7'b1100011,
    OPC_JALR      = 7'b1100111,
    OPC_JAL       = 7'b1101111,
    OPC_SYSTEM    = 7'b1110011
  } opcode_t;

  typedef enum logic [2:0] {
    IMM_I,
    IMM_S,
    IMM_B,
    IMM_U,
    IMM_J
  } imm_sel_t;

  typedef enum logic [1:0] {
    A_RS1,
    A_PC,
    A_ZERO
  } a_sel_t;

  typedef enum logic {
    B_RS2,
    B_IMM
  } b_sel_t;

  typedef enum logic [1:0] {
    WB_ALU,
    WB_MEM,
    WB_PC_SEQ
  } wb_sel_t;

  typedef enum logic [1:0] {
    JUMP_NONE,
    JUMP_BRANCH,
    JUMP_JAL,
    JUMP_JALR
  } jump_t;

  // Values match funct3 of BRANCH.
  typedef enum logic [2:0] {
    BR_EQ  = 3'b000,
    BR_NE  = 3'b001,
    BR_LT  = 3'b100,
    BR_GE  = 3'b101,
    BR_LTU = 3'b110,
    BR_GEU = 3'b111
  } br_cond_t;

  // Values match funct3[1:0] of LOAD/STORE.
  typedef enum logic [1:0] {
    MEM_B,
    MEM_H,
    MEM_W,
    MEM_D
  } mem_size_t;

  typedef struct packed {
    logic      illegal;
    reg_addr_t rs1;
    reg_addr_t rs2;
    reg_addr_t rd;
    logic      rd_write;
    imm_sel_t  imm_sel;
    a_sel_t    a_sel;
    b_sel_t    b_sel;
    alu_op_t   alu_op;
    logic      alu_w;
    logic      mem_read;
    logic      mem_write;
    mem_size_t mem_size;
    logic      mem_unsigned;
    br_cond_t  br_cond;
    jump_t     jump;
    wb_sel_t   wb_sel;
  } ctrl_t;

endpackage

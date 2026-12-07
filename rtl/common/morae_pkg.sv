package morae_pkg;

  localparam int XLEN  = 64;
  localparam int OFF_W = $clog2(XLEN/8);

  typedef logic [XLEN-1:0]   xlen_t;
  typedef logic [XLEN/8-1:0] strb_t;
  typedef logic [31:0]       inst_t;
  typedef logic [4:0]        reg_addr_t;

  function automatic xlen_t sext32(logic [31:0] x);
    return {{(XLEN-32){x[31]}}, x};
  endfunction

  function automatic xlen_t zext32(logic [31:0] x);
    return {{(XLEN-32){1'b0}}, x};
  endfunction

  typedef enum logic [6:0] {
    OPC_LOAD      = 7'b0000011,
    OPC_LOAD_FP   = 7'b0000111,
    OPC_MISC_MEM  = 7'b0001111,
    OPC_OP_IMM    = 7'b0010011,
    OPC_AUIPC     = 7'b0010111,
    OPC_OP_IMM_32 = 7'b0011011,
    OPC_STORE     = 7'b0100011,
    OPC_STORE_FP  = 7'b0100111,
    OPC_OP        = 7'b0110011,
    OPC_LUI       = 7'b0110111,
    OPC_OP_32     = 7'b0111011,
    OPC_BRANCH    = 7'b1100011,
    OPC_JALR      = 7'b1100111,
    OPC_JAL       = 7'b1101111,
    OPC_SYSTEM    = 7'b1110011
  } opcode_t;

  typedef enum logic [1:0] {
    A_RS1,
    A_PC,
    A_ZERO
  } alu_a_sel_t;

  typedef enum logic {
    B_RS2,
    B_IMM
  } alu_b_sel_t;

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

  typedef enum logic [2:0] {
    BR_EQ  = 3'b000,
    BR_NE  = 3'b001,
    BR_LT  = 3'b100,
    BR_GE  = 3'b101,
    BR_LTU = 3'b110,
    BR_GEU = 3'b111
  } br_cond_t;

  typedef enum logic [1:0] {
    MEM_B = 2'b00,
    MEM_H = 2'b01,
    MEM_W = 2'b10,
    MEM_D = 2'b11
  } mem_size_t;

  typedef enum logic [1:0] {
    WB_ALU,
    WB_MEM,
    WB_PC_SEQ
  } wb_sel_t;

  typedef struct packed {
    reg_addr_t  rs1;
    reg_addr_t  rs2;
    reg_addr_t  rd;
    xlen_t      imm;
    alu_a_sel_t alu_a_sel;
    alu_b_sel_t alu_b_sel;
    alu_op_t    alu_op;
    logic       alu_word;
    br_cond_t   br_cond;
    logic       branch;
    logic       jump;
    logic       mem_read;
    logic       mem_write;
    mem_size_t  mem_size;
    logic       mem_unsigned;
    logic       rd_write;
    wb_sel_t    wb_sel;
    logic       illegal;
  } ctrl_t;

  typedef struct packed {
    logic      valid;
    xlen_t     pc_rdata;
    inst_t     insn;
    reg_addr_t rd_addr;
    xlen_t     rd_wdata;
    xlen_t     mem_addr;
    strb_t     mem_rmask;
    strb_t     mem_wmask;
    xlen_t     mem_wdata;
  } commit_t;

endpackage

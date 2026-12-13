module morae_csr_file
  import morae_pkg::*;
#(
  parameter bit    ExtA,
  parameter bit    ExtB,
  parameter bit    ExtC,
  parameter xlen_t HartId
) (
  input  logic      clk_i,
  input  logic      rst_ni,

  input  logic      csr_access_i,
  input  csr_op_e   csr_op_i,
  input  csr_addr_e csr_addr_i,
  input  xlen_t     csr_operand_i,
  output xlen_t     csr_rdata_o,
  output logic      csr_illegal_o,
`ifdef RVFI
  output logic      rvfi_csr_write_o,
  output csr_addr_e rvfi_csr_addr_o,
  output xlen_t     rvfi_csr_wdata_o,
`endif

  input  xlen_t     pc_i,
  input  exc_t      exc_i,
  input  logic      mret_i,
  input  logic      instr_retired_i,
  input  xlen_t     mtime_i,
  output xlen_t     mtvec_base_o,
  output xlen_t     mepc_o
);

  localparam int MSTATUS_MIE      = 3;
  localparam int MSTATUS_MPIE     = 7;
  localparam int MSTATUS_MPP      = 11;
  localparam int MCOUNTINHIBIT_CY = 0;
  localparam int MCOUNTINHIBIT_IR = 2;
  localparam int MISA_A           = 0;
  localparam int MISA_B           = 1;
  localparam int MISA_C           = 2;
  localparam int MISA_I           = 8;

  localparam logic [1:0] PRIV_M = 2'b11;
  localparam logic [1:0] MXL_64 = 2'd2;

  localparam xlen_t MISA       = {MXL_64, {(XLEN-2){1'b0}}} | (xlen_t'(ExtA) << MISA_A)
                               | (xlen_t'(ExtB) << MISA_B) | (xlen_t'(ExtC) << MISA_C)
                               | (xlen_t'(1) << MISA_I);
  localparam xlen_t MTVEC_MASK = ~xlen_t'(2);
  localparam xlen_t MEPC_MASK  = ExtC ? ~xlen_t'(1) : ~xlen_t'(3);

  typedef struct packed {
    logic        mstatus_mie;
    logic        mstatus_mpie;
    xlen_t       mtvec;
    logic        mcountinhibit_cy;
    logic        mcountinhibit_ir;
    xlen_t       mscratch;
    xlen_t       mepc;
    xlen_t       mcause;
    xlen_t       mtval;
    logic [63:0] mcycle;
    logic [63:0] minstret;
  } csr_state_t;

  csr_state_t csr_q, csr_d;
  logic       csr_exists, csr_read_only, csr_write, csr_we;
  xlen_t      csr_wdata;

  function automatic xlen_t read_csr(csr_addr_e addr, csr_state_t s, xlen_t mtime);
    xlen_t value = '0;
    unique case (addr) inside
      CSR_MSTATUS: begin
        value[MSTATUS_MIE]      = s.mstatus_mie;
        value[MSTATUS_MPIE]     = s.mstatus_mpie;
        value[MSTATUS_MPP +: 2] = PRIV_M;
      end
      CSR_MISA:          value = MISA;
      CSR_MTVEC:         value = s.mtvec;
      CSR_MCOUNTINHIBIT: begin
        value[MCOUNTINHIBIT_CY] = s.mcountinhibit_cy;
        value[MCOUNTINHIBIT_IR] = s.mcountinhibit_ir;
      end
      CSR_MSCRATCH:      value = s.mscratch;
      CSR_MEPC:          value = s.mepc;
      CSR_MCAUSE:        value = s.mcause;
      CSR_MTVAL:         value = s.mtval;
      CSR_MCYCLE,
      CSR_CYCLE:         value = s.mcycle;
      CSR_MINSTRET,
      CSR_INSTRET:       value = s.minstret;
      CSR_TIME:          value = mtime;
      CSR_MHARTID:       value = HartId;
      default:           value = '0;
    endcase
    return value;
  endfunction

  always_comb begin
    unique case (csr_addr_i) inside
      CSR_MSTATUS, CSR_MISA, CSR_MIE, CSR_MTVEC, CSR_MCOUNTINHIBIT,
      [CSR_MHPMEVENT3:CSR_MHPMEVENT31],
      CSR_MSCRATCH, CSR_MEPC, CSR_MCAUSE, CSR_MTVAL, CSR_MIP,
      CSR_MCYCLE, CSR_MINSTRET, [CSR_MHPMCOUNTER3:CSR_MHPMCOUNTER31],
      CSR_CYCLE, CSR_TIME, CSR_INSTRET, [CSR_HPMCOUNTER3:CSR_HPMCOUNTER31],
      CSR_MVENDORID, CSR_MARCHID, CSR_MIMPID, CSR_MHARTID, CSR_MCONFIGPTR:
               csr_exists = 1'b1;
      default: csr_exists = 1'b0;
    endcase
  end

  assign csr_read_only = csr_addr_i[11:10] == 2'b11;
  assign csr_write     = csr_access_i && csr_op_i != CSR_OP_READ;
  assign csr_illegal_o = csr_access_i && (!csr_exists || (csr_write && csr_read_only));
  assign csr_we        = csr_write && !exc_i.valid;
  assign csr_rdata_o   = read_csr(csr_addr_i, csr_q, mtime_i);

  always_comb begin
    unique case (csr_op_i)
      CSR_OP_WRITE: csr_wdata = csr_operand_i;
      CSR_OP_SET:   csr_wdata = csr_rdata_o | csr_operand_i;
      CSR_OP_CLEAR: csr_wdata = csr_rdata_o & ~csr_operand_i;
      default:      csr_wdata = csr_rdata_o;
    endcase
  end

  always_comb begin
    csr_d = csr_q;
    if (!csr_q.mcountinhibit_cy)                   csr_d.mcycle   = csr_q.mcycle + 1;
    if (!csr_q.mcountinhibit_ir && instr_retired_i) csr_d.minstret = csr_q.minstret + 1;

    if (csr_we) begin
      unique case (csr_addr_i)
        CSR_MSTATUS: begin
          csr_d.mstatus_mie  = csr_wdata[MSTATUS_MIE];
          csr_d.mstatus_mpie = csr_wdata[MSTATUS_MPIE];
        end
        CSR_MTVEC:         csr_d.mtvec = csr_wdata & MTVEC_MASK;
        CSR_MCOUNTINHIBIT: begin
          csr_d.mcountinhibit_cy = csr_wdata[MCOUNTINHIBIT_CY];
          csr_d.mcountinhibit_ir = csr_wdata[MCOUNTINHIBIT_IR];
        end
        CSR_MSCRATCH:      csr_d.mscratch = csr_wdata;
        CSR_MEPC:          csr_d.mepc     = csr_wdata & MEPC_MASK;
        CSR_MCAUSE:        csr_d.mcause   = csr_wdata;
        CSR_MTVAL:         csr_d.mtval    = csr_wdata;
        CSR_MCYCLE:        csr_d.mcycle   = csr_wdata;
        CSR_MINSTRET:      csr_d.minstret = csr_wdata;
        default: ;
      endcase
    end

    if (exc_i.valid) begin
      csr_d.mepc         = pc_i;
      csr_d.mcause       = xlen_t'(exc_i.cause);
      csr_d.mtval        = exc_i.tval;
      csr_d.mstatus_mpie = csr_q.mstatus_mie;
      csr_d.mstatus_mie  = 1'b0;
    end else if (mret_i) begin
      csr_d.mstatus_mie  = csr_q.mstatus_mpie;
      csr_d.mstatus_mpie = 1'b1;
    end
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) csr_q <= '0;
    else         csr_q <= csr_d;
  end

  assign mtvec_base_o = {csr_q.mtvec[XLEN-1:2], 2'b00};
  assign mepc_o       = csr_q.mepc;

`ifdef RVFI
  assign rvfi_csr_write_o = csr_we || (mret_i && !exc_i.valid);
  assign rvfi_csr_addr_o  = mret_i ? CSR_MSTATUS : csr_addr_i;
  assign rvfi_csr_wdata_o = read_csr(rvfi_csr_addr_o, csr_d, mtime_i);
`endif

endmodule

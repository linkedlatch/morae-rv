module morae_alu
  import morae_pkg::*;
(
  input  xlen_t   a,
  input  xlen_t   b,
  input  alu_op_t op,
  input  logic    w,
  output xlen_t   y
);

  localparam int SHAMT_W = $clog2(XLEN);

  xlen_t              a_in, r;
  logic [SHAMT_W-1:0] shamt;

  always_comb begin
    a_in  = a;
    shamt = b[SHAMT_W-1:0];
    if (w) begin
      a_in  = (op == ALU_SRA) ? sext32(a[31:0]) : zext32(a[31:0]);
      shamt[SHAMT_W-1] = 1'b0;
    end
  end

  always_comb begin
    case (op)
      ALU_ADD:  r = a_in + b;
      ALU_SUB:  r = a_in - b;
      ALU_SLL:  r = a_in << shamt;
      ALU_SLT:  r = xlen_t'($signed(a_in) < $signed(b));
      ALU_SLTU: r = xlen_t'(a_in < b);
      ALU_XOR:  r = a_in ^ b;
      ALU_SRL:  r = a_in >> shamt;
      ALU_SRA:  r = $signed(a_in) >>> shamt;
      ALU_OR:   r = a_in | b;
      ALU_AND:  r = a_in & b;
      default:  r = 'x;
    endcase
  end

  assign y = w ? sext32(r[31:0]) : r;

endmodule

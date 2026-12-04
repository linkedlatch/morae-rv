module morae_alu
  import morae_pkg::*;
(
  input  word_t   a,
  input  word_t   b,
  input  alu_op_t op,
  // RV64 *W ops: operate on the low 32 bits, sign-extend the 32-bit result
  input  logic    w,
  output word_t   y
);

  localparam int SHAMT_W = $clog2(XLEN);

  word_t              a_in, r;
  logic [SHAMT_W-1:0] shamt;

  always_comb begin
    a_in  = a;
    shamt = b[SHAMT_W-1:0];
    if (w) begin
      // Only SRL/SRA observe the upper half of a; prepare it for 32-bit semantics.
      a_in  = (op == ALU_SRA) ? sext32(a[31:0]) : zext32(a[31:0]);
      shamt[SHAMT_W-1] = 1'b0;
    end
  end

  always_comb begin
    case (op)
      ALU_ADD:  r = a_in + b;
      ALU_SUB:  r = a_in - b;
      ALU_SLL:  r = a_in << shamt;
      ALU_SLT:  r = word_t'($signed(a_in) < $signed(b));
      ALU_SLTU: r = word_t'(a_in < b);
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

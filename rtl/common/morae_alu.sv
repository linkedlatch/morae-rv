module morae_alu
  import morae_pkg::*;
(
  input  xlen_t   a,
  input  xlen_t   b,
  input  alu_op_t op,
  input  logic    word,
  output xlen_t   y
);

  localparam int SHAMT_W = $clog2(XLEN);

  xlen_t              a_in, res;
  logic [SHAMT_W-1:0] shamt;

  always_comb begin
    a_in  = a;
    shamt = b[SHAMT_W-1:0];
    if (word) begin
      a_in  = (op == ALU_SRA) ? sext32(a[31:0]) : zext32(a[31:0]);
      shamt[SHAMT_W-1] = 1'b0;
    end
  end

  always_comb begin
    unique case (op)
      ALU_ADD:  res = a_in + b;
      ALU_SUB:  res = a_in - b;
      ALU_SLL:  res = a_in << shamt;
      ALU_SLT:  res = xlen_t'($signed(a_in) < $signed(b));
      ALU_SLTU: res = xlen_t'(a_in < b);
      ALU_XOR:  res = a_in ^ b;
      ALU_SRL:  res = a_in >> shamt;
      ALU_SRA:  res = $signed(a_in) >>> shamt;
      ALU_OR:   res = a_in | b;
      ALU_AND:  res = a_in & b;
      default:  res = 'x;
    endcase
  end

  assign y = word ? sext32(res[31:0]) : res;

endmodule

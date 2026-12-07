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

  function automatic xlen_t reverse(xlen_t x);
    for (int i = 0; i < XLEN; i++) reverse[i] = x[XLEN-1-i];
  endfunction

  xlen_t              a_in, b_add, sum, sh_in, sh_out, res;
  logic               sub, carry, lt, ltu;
  logic [SHAMT_W-1:0] shamt;

  always_comb begin
    a_in  = a;
    shamt = b[SHAMT_W-1:0];
    if (word) begin
      a_in  = (op == ALU_SRA) ? sext32(a[31:0]) : zext32(a[31:0]);
      shamt[SHAMT_W-1] = 1'b0;
    end
  end

  assign sub          = op inside {ALU_SUB, ALU_SLT, ALU_SLTU};
  assign b_add        = sub ? ~b : b;
  assign {carry, sum} = {1'b0, a_in} + {1'b0, b_add} + (XLEN+1)'(sub);
  assign ltu          = !carry;
  assign lt           = (a_in[XLEN-1] == b[XLEN-1]) ? sum[XLEN-1] : a_in[XLEN-1];

  assign sh_in  = (op == ALU_SLL) ? reverse(a_in) : a_in;
  assign sh_out = xlen_t'($signed({op == ALU_SRA && a_in[XLEN-1], sh_in}) >>> shamt);

  always_comb begin
    unique case (op)
      ALU_ADD,
      ALU_SUB:  res = sum;
      ALU_SLL:  res = reverse(sh_out);
      ALU_SLT:  res = xlen_t'(lt);
      ALU_SLTU: res = xlen_t'(ltu);
      ALU_XOR:  res = a_in ^ b;
      ALU_SRL,
      ALU_SRA:  res = sh_out;
      ALU_OR:   res = a_in | b;
      ALU_AND:  res = a_in & b;
      default:  res = 'x;
    endcase
  end

  assign y = word ? sext32(res[31:0]) : res;

endmodule

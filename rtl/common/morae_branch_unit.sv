module morae_branch_unit
  import morae_pkg::*;
(
  input  word_t    a,
  input  word_t    b,
  input  br_cond_t cond,
  output logic     taken
);

  always_comb begin
    unique case (cond)
      BR_EQ:   taken = a == b;
      BR_NE:   taken = a != b;
      BR_LT:   taken = $signed(a) <  $signed(b);
      BR_GE:   taken = $signed(a) >= $signed(b);
      BR_LTU:  taken = a <  b;
      BR_GEU:  taken = a >= b;
      default: taken = 1'b0;
    endcase
  end

endmodule

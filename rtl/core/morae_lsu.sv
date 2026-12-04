module morae_lsu
  import morae_pkg::*;
(
  input  word_t      addr,
  input  logic [2:0] funct3,
  input  logic       mem_write,
  input  word_t      store_data,
  output word_t      load_data,

  output word_t      dmem_addr,
  output word_t      dmem_wdata,
  output strb_t      dmem_wstrb,
  input  word_t      dmem_rdata
);

  localparam int OFF_W = $clog2(XLEN/8);

  logic [OFF_W-1:0] offset;
  logic [31:0]      shifted;

  assign offset    = addr[OFF_W-1:0];
  assign dmem_addr = addr;

  // Stores: replicate the data across the bus, select bytes with the strobe.
  always_comb begin
    unique case (funct3[1:0])
      2'b00: begin  // SB
        dmem_wdata = {(XLEN/8){store_data[7:0]}};
        dmem_wstrb = strb_t'(8'h01) << offset;
      end
      2'b01: begin  // SH
        dmem_wdata = {(XLEN/16){store_data[15:0]}};
        dmem_wstrb = strb_t'(8'h03) << offset;
      end
      2'b10: begin  // SW
        dmem_wdata = {(XLEN/32){store_data[31:0]}};
        dmem_wstrb = strb_t'(8'h0f) << offset;
      end
      default: begin  // SD
        dmem_wdata = store_data;
        dmem_wstrb = '1;
      end
    endcase
    if (!mem_write) dmem_wstrb = '0;
  end

  // Loads: shift the addressed bytes down, then sign/zero-extend.
  assign shifted = 32'(dmem_rdata >> {offset, 3'b000});

  always_comb begin
    unique case (funct3)
      3'b000:  load_data = {{(XLEN-8){shifted[7]}},   shifted[7:0]};   // LB
      3'b001:  load_data = {{(XLEN-16){shifted[15]}}, shifted[15:0]};  // LH
      3'b010:  load_data = sext32(shifted);                            // LW
      3'b100:  load_data = {{(XLEN-8){1'b0}},  shifted[7:0]};          // LBU
      3'b101:  load_data = {{(XLEN-16){1'b0}}, shifted[15:0]};         // LHU
      3'b110:  load_data = zext32(shifted);                            // LWU
      default: load_data = dmem_rdata;                                 // LD
    endcase
  end

endmodule

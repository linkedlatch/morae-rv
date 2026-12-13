module morae_lsu
  import morae_pkg::*;
(
  input  xlen_t      addr_i,
  input  mem_width_e mem_width_i,
  input  logic       mem_unsigned_i,
  input  logic       mem_read_i,
  input  logic       mem_write_i,
  input  xlen_t      store_data_i,
  output xlen_t      load_data_o,
  output logic       load_misaligned_o,
  output logic       store_misaligned_o,
`ifdef RVFI
  output strb_t      mem_rmask_o,
`endif

  output xlen_t      dmem_addr_o,
  output logic       dmem_re_o,
  output xlen_t      dmem_wdata_o,
  output strb_t      dmem_wstrb_o,
  input  xlen_t      dmem_rdata_i
);

  logic [BYTE_OFFSET_W-1:0] byte_offset;
  logic [BYTE_OFFSET_W+2:0] shamt;
  xlen_t                    rdata_rotated;
  strb_t                    byte_mask;
  logic                     misaligned;

  assign byte_offset = addr_i[BYTE_OFFSET_W-1:0];
  assign shamt       = {byte_offset, 3'b000};
  assign dmem_addr_o = addr_i;
  assign dmem_re_o   = mem_read_i;

  always_comb begin
    unique case (mem_width_i)
      MEM_B: byte_mask = strb_t'(8'h01) << byte_offset;
      MEM_H: byte_mask = strb_t'(8'h03) << byte_offset;
      MEM_W: byte_mask = strb_t'(8'h0f) << byte_offset;
      MEM_D: byte_mask = '1;
    endcase
  end

`ifdef RVFI
  assign mem_rmask_o  = mem_read_i  ? byte_mask : '0;
`endif
  assign dmem_wstrb_o = mem_write_i ? byte_mask : '0;

  always_comb begin
    unique case (mem_width_i)
      MEM_B: misaligned = 1'b0;
      MEM_H: misaligned = byte_offset[0];
      MEM_W: misaligned = byte_offset[1:0] != '0;
      MEM_D: misaligned = byte_offset != '0;
    endcase
  end

  assign load_misaligned_o  = mem_read_i  && !mem_write_i && misaligned;
  assign store_misaligned_o = mem_write_i && misaligned;

  assign dmem_wdata_o  = xlen_t'({store_data_i, store_data_i} >> -shamt);
  assign rdata_rotated = xlen_t'({dmem_rdata_i, dmem_rdata_i} >> shamt);

  always_comb begin
    unique case (mem_width_i)
      MEM_B: load_data_o = mem_unsigned_i
                         ? {{(XLEN-8){1'b0}}, rdata_rotated[7:0]}
                         : {{(XLEN-8){rdata_rotated[7]}}, rdata_rotated[7:0]};
      MEM_H: load_data_o = mem_unsigned_i
                         ? {{(XLEN-16){1'b0}}, rdata_rotated[15:0]}
                         : {{(XLEN-16){rdata_rotated[15]}}, rdata_rotated[15:0]};
      MEM_W: load_data_o = mem_unsigned_i ? zext32(rdata_rotated[31:0])
                                          : sext32(rdata_rotated[31:0]);
      MEM_D: load_data_o = rdata_rotated;
    endcase
  end

endmodule

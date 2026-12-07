module morae_lsu
  import morae_pkg::*;
(
  input  word_t     addr,
  input  mem_size_t size,
  input  logic      mem_unsigned,
  input  logic      mem_read,
  input  logic      mem_write,
  input  word_t     store_data,
  output word_t     load_data,
  output logic      misaligned,

  output word_t     dmem_addr,
  output logic      dmem_re,
  output word_t     dmem_wdata,
  output strb_t     dmem_wstrb,
  input  word_t     dmem_rdata
);

  localparam int OFF_W = $clog2(XLEN/8);

  logic [OFF_W-1:0] offset;
  logic [31:0]      shifted;

  assign offset    = addr[OFF_W-1:0];
  assign dmem_addr = addr;
  assign dmem_re   = mem_read;

  // Accesses must be naturally aligned (misaligned ones will trap, as in Spike).
  always_comb begin
    unique case (size)
      MEM_B: misaligned = 1'b0;
      MEM_H: misaligned = offset[0];
      MEM_W: misaligned = offset[1:0] != '0;
      MEM_D: misaligned = offset != '0;
    endcase
    if (!(mem_read || mem_write)) misaligned = 1'b0;
  end

  // Stores: replicate the data across the bus, select bytes with the strobe.
  always_comb begin
    unique case (size)
      MEM_B: begin
        dmem_wdata = {(XLEN/8){store_data[7:0]}};
        dmem_wstrb = strb_t'(8'h01) << offset;
      end
      MEM_H: begin
        dmem_wdata = {(XLEN/16){store_data[15:0]}};
        dmem_wstrb = strb_t'(8'h03) << offset;
      end
      MEM_W: begin
        dmem_wdata = {(XLEN/32){store_data[31:0]}};
        dmem_wstrb = strb_t'(8'h0f) << offset;
      end
      MEM_D: begin
        dmem_wdata = store_data;
        dmem_wstrb = '1;
      end
    endcase
    if (!mem_write) dmem_wstrb = '0;
  end

  // Loads: shift the addressed bytes down, then sign/zero-extend.
  assign shifted = 32'(dmem_rdata >> {offset, 3'b000});

  always_comb begin
    unique case (size)
      MEM_B: load_data = mem_unsigned ? {{(XLEN-8){1'b0}}, shifted[7:0]}
                                      : {{(XLEN-8){shifted[7]}}, shifted[7:0]};
      MEM_H: load_data = mem_unsigned ? {{(XLEN-16){1'b0}}, shifted[15:0]}
                                      : {{(XLEN-16){shifted[15]}}, shifted[15:0]};
      MEM_W: load_data = mem_unsigned ? zext32(shifted) : sext32(shifted);
      MEM_D: load_data = dmem_rdata;
    endcase
  end

endmodule

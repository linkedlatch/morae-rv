module morae_lsu
  import morae_pkg::*;
(
  input  xlen_t     addr,
  input  mem_size_t mem_size,
  input  logic      mem_unsigned,
  input  logic      mem_read,
  input  logic      mem_write,
  input  xlen_t     store_data,
  output xlen_t     load_data,
  output logic      misaligned,
  output strb_t     rmask,

  output xlen_t     dmem_addr,
  output logic      dmem_re,
  output xlen_t     dmem_wdata,
  output strb_t     dmem_wstrb,
  input  xlen_t     dmem_rdata
);

  logic [OFF_W-1:0] offset;
  logic [31:0]      shifted;
  strb_t            mask;

  assign offset    = addr[OFF_W-1:0];
  assign dmem_addr = addr;
  assign dmem_re   = mem_read;

  always_comb begin
    unique case (mem_size)
      MEM_B: mask = strb_t'(8'h01) << offset;
      MEM_H: mask = strb_t'(8'h03) << offset;
      MEM_W: mask = strb_t'(8'h0f) << offset;
      MEM_D: mask = '1;
    endcase
  end

  assign rmask      = mem_read  ? mask : '0;
  assign dmem_wstrb = mem_write ? mask : '0;

  always_comb begin
    unique case (mem_size)
      MEM_B: misaligned = 1'b0;
      MEM_H: misaligned = offset[0];
      MEM_W: misaligned = offset[1:0] != '0;
      MEM_D: misaligned = offset != '0;
    endcase
    if (!(mem_read || mem_write)) misaligned = 1'b0;
  end

  always_comb begin
    unique case (mem_size)
      MEM_B: dmem_wdata = {(XLEN/8){store_data[7:0]}};
      MEM_H: dmem_wdata = {(XLEN/16){store_data[15:0]}};
      MEM_W: dmem_wdata = {(XLEN/32){store_data[31:0]}};
      MEM_D: dmem_wdata = store_data;
    endcase
  end

  assign shifted = 32'(dmem_rdata >> {offset, 3'b000});

  always_comb begin
    unique case (mem_size)
      MEM_B: load_data = mem_unsigned ? {{(XLEN-8){1'b0}}, shifted[7:0]}
                                      : {{(XLEN-8){shifted[7]}}, shifted[7:0]};
      MEM_H: load_data = mem_unsigned ? {{(XLEN-16){1'b0}}, shifted[15:0]}
                                      : {{(XLEN-16){shifted[15]}}, shifted[15:0]};
      MEM_W: load_data = mem_unsigned ? zext32(shifted) : sext32(shifted);
      MEM_D: load_data = dmem_rdata;
    endcase
  end

endmodule

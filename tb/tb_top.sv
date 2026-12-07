module tb_top;
  import morae_pkg::*;

  localparam word_t MEM_BASE = 64'h8000_0000;
  localparam int    MEM_SIZE = 1 << 20;

  logic clk = 1'b0;
  logic rst_n;

  word_t imem_addr, imem_rdata;
  word_t dmem_addr, dmem_wdata, dmem_rdata;
  logic  dmem_re;
  strb_t dmem_wstrb;
  logic  exc_illegal, exc_misaligned;
  logic  i_oor, d_oor;
  inst_t inst;

  word_t       tohost;
  int unsigned max_cycles;

  always #5 clk = ~clk;

  morae_sc_core #(
    .RESET_PC (MEM_BASE)
  ) u_core (
    .clk,
    .rst_n,
    .imem_addr,
    .imem_rdata,
    .dmem_addr,
    .dmem_re,
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata,
    .exc_illegal,
    .exc_misaligned
  );

  morae_mem #(
    .BASE (MEM_BASE),
    .SIZE (MEM_SIZE)
  ) u_mem (
    .clk,
    .i_addr  (imem_addr),
    .i_rdata (imem_rdata),
    .i_oor,
    .d_addr  (dmem_addr),
    .d_wdata (dmem_wdata),
    .d_wstrb (dmem_wstrb),
    .d_rdata (dmem_rdata),
    .d_oor
  );

  assign inst = inst_t'(imem_rdata >> {imem_addr[2], 5'b0});

  initial begin
    if (!$value$plusargs("tohost=%h", tohost)) $fatal(1, "missing +tohost=<addr>");
    if (!$value$plusargs("max_cycles=%d", max_cycles)) max_cycles = 100000;
    if ($test$plusargs("trace")) begin
      $dumpfile("build/wave.fst");
      $dumpvars(0, tb_top);
    end
    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
  end

  int unsigned cycles = 0;

  always @(posedge clk) begin
    if (rst_n) begin
      cycles <= cycles + 1;
      if (imem_addr[1:0] != 2'b00) $fatal(1, "misaligned pc=%016h", imem_addr);
      if (i_oor) $fatal(1, "fetch outside memory: pc=%016h", imem_addr);
      if (exc_illegal) $fatal(1, "illegal instruction: pc=%016h inst=%08h", imem_addr, inst);
      if (exc_misaligned) $fatal(1, "misaligned access: pc=%016h addr=%016h", imem_addr, dmem_addr);
      if ((dmem_re || dmem_wstrb != '0) && d_oor)
        $fatal(1, "data access outside memory: pc=%016h addr=%016h", imem_addr, dmem_addr);
      if (dmem_wstrb != '0 && dmem_addr == tohost) begin
        // tohost is written with SW or SD; the low 32 bits carry the result.
        if (dmem_wdata[31:0] == 32'd1) begin
          $display("PASS (%0d cycles)", cycles);
          $finish;
        end else begin
          $fatal(1, "FAIL: test %0d (pc=%016h)", dmem_wdata[31:0] >> 1, imem_addr);
        end
      end
      if (cycles >= max_cycles) $fatal(1, "TIMEOUT after %0d cycles (pc=%016h)", cycles, imem_addr);
    end
  end

endmodule

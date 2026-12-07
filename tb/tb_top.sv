module tb_top
  import morae_pkg::*;
#(
  parameter xlen_t MEM_BASE,
  parameter int    MEM_SIZE
);

  logic clk;
  logic rst_n;

  xlen_t imem_addr, imem_rdata;
  xlen_t dmem_addr, dmem_wdata, dmem_rdata;
  logic  dmem_re;
  strb_t dmem_wstrb;
  logic  exc_illegal, exc_mem_misaligned;
  logic  imem_fault, dmem_fault;
  inst_t inst;

  xlen_t       tohost;
  int unsigned max_cycles;
  int unsigned cycle;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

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
    .exc_mem_misaligned
  );

  morae_mem #(
    .BASE (MEM_BASE),
    .SIZE (MEM_SIZE)
  ) u_mem (
    .clk,
    .imem_addr,
    .imem_rdata,
    .imem_fault,
    .dmem_addr,
    .dmem_wdata,
    .dmem_wstrb,
    .dmem_rdata,
    .dmem_fault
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

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cycle <= 1;
    end else begin
      cycle <= cycle + 1;
      if (imem_addr[1:0] != 2'b00) $fatal(1, "misaligned pc=%016h", imem_addr);
      if (imem_fault) $fatal(1, "fetch outside memory: pc=%016h", imem_addr);
      if (inst == 32'h00000073) $fatal(1, "ecall: pc=%016h", imem_addr);
      if (inst == 32'h00100073) $fatal(1, "ebreak: pc=%016h", imem_addr);
      if (exc_illegal) $fatal(1, "illegal instruction: pc=%016h inst=%08h", imem_addr, inst);
      if (exc_mem_misaligned) $fatal(1, "misaligned access: pc=%016h addr=%016h", imem_addr, dmem_addr);
      if ((dmem_re || dmem_wstrb != '0) && dmem_fault)
        $fatal(1, "data access outside memory: pc=%016h addr=%016h", imem_addr, dmem_addr);
      if (dmem_wstrb != '0 && dmem_addr == tohost) begin
        if (dmem_wdata[31:0] == 32'd1) begin
          $display("PASS (%0d cycles)", cycle);
          $finish;
        end else begin
          $fatal(1, "FAIL: test %0d (pc=%016h)", dmem_wdata[31:0] >> 1, imem_addr);
        end
      end
      if (cycle >= max_cycles) $fatal(1, "TIMEOUT after %0d cycles (pc=%016h)", cycle, imem_addr);
    end
  end

endmodule

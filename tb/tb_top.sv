module tb_top
  import morae_pkg::*;
#(
  parameter xlen_t MEM_BASE,
  parameter int    MEM_SIZE
);

  logic clk;
  logic rst_n;

  xlen_t imem_addr;
  inst_t imem_rdata;
  xlen_t dmem_addr, dmem_wdata, dmem_rdata;
  logic  dmem_re;
  strb_t dmem_wstrb;
  logic  exc_illegal, exc_mem_misaligned;
  logic  imem_fault, dmem_fault;
  inst_t inst;

  commit_t commit [1];

  xlen_t       tohost;
  int unsigned max_cycles;
  int unsigned cycle;
  int          commitlog;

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
    .exc_mem_misaligned,
    .commit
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

  assign inst = imem_rdata;

  function automatic string inst_str(inst_t i);
    return (i[1:0] == 2'b11) ? $sformatf("%08h", i) : $sformatf("%04h", i[15:0]);
  endfunction

  task automatic log_commit(commit_t c);
    string s;
    xlen_t wdata;
    if (!c.valid || commitlog == 0) return;
    s = $sformatf("core   0: 3 0x%016h (0x%s)", c.pc_rdata, inst_str(c.insn));
    if (c.rd_addr != '0) s = {s, $sformatf(" x%0d 0x%016h", c.rd_addr, c.rd_wdata)};
    if (c.mem_rmask != '0) s = {s, $sformatf(" mem 0x%016h", c.mem_addr)};
    if (c.mem_wmask != '0) begin
      wdata = c.mem_wdata >> {c.mem_addr[OFF_W-1:0], 3'b000};
      unique case ($countones(c.mem_wmask))
        1:       s = {s, $sformatf(" mem 0x%016h 0x%02h", c.mem_addr, wdata[7:0])};
        2:       s = {s, $sformatf(" mem 0x%016h 0x%04h", c.mem_addr, wdata[15:0])};
        4:       s = {s, $sformatf(" mem 0x%016h 0x%08h", c.mem_addr, wdata[31:0])};
        default: s = {s, $sformatf(" mem 0x%016h 0x%016h", c.mem_addr, wdata)};
      endcase
    end
    $fdisplay(commitlog, "%s", s);
  endtask

  initial begin
    string path;
    if (!$value$plusargs("tohost=%h", tohost)) $fatal(1, "missing +tohost=<addr>");
    if (!$value$plusargs("max_cycles=%d", max_cycles)) max_cycles = 100000;
    if ($value$plusargs("commitlog=%s", path)) commitlog = $fopen(path, "w");
    if ($value$plusargs("trace=%s", path)) begin
      $dumpfile(path);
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
      if (imem_fault) $fatal(1, "fetch outside memory: pc=%016h", imem_addr);
      if (inst == 32'h00000073) $fatal(1, "ecall: pc=%016h", imem_addr);
      if (inst == 32'h00100073 || inst[15:0] == 16'h9002)
        $fatal(1, "ebreak: pc=%016h inst=%s", imem_addr, inst_str(inst));
      if (exc_illegal) $fatal(1, "illegal instruction: pc=%016h inst=%s", imem_addr, inst_str(inst));
      if (exc_mem_misaligned) $fatal(1, "misaligned access: pc=%016h addr=%016h", imem_addr, dmem_addr);
      if ((dmem_re || dmem_wstrb != '0) && dmem_fault)
        $fatal(1, "data access outside memory: pc=%016h addr=%016h", imem_addr, dmem_addr);
      foreach (commit[i]) begin
        log_commit(commit[i]);
        if (commit[i].valid && commit[i].mem_wmask != '0 && commit[i].mem_addr == tohost) begin
          if (commitlog != 0) $fclose(commitlog);
          if (commit[i].mem_wdata[31:0] == 32'd1) begin
            $display("PASS (%0d cycles)", cycle);
            $finish;
          end else begin
            $fatal(1, "FAIL: test %0d (pc=%016h)", commit[i].mem_wdata[31:0] >> 1, commit[i].pc_rdata);
          end
        end
      end
      if (cycle >= max_cycles) $fatal(1, "TIMEOUT after %0d cycles (pc=%016h)", cycle, imem_addr);
    end
  end

endmodule

module tb_top
  import morae_pkg::*;
#(
  parameter xlen_t MemBase,
  parameter int    MemSizeBytes,
  parameter bit    ExtA,
  parameter bit    ExtB,
  parameter bit    ExtC,
  parameter bit    ExtZicsr
);

  logic clk;
  logic rst_n;

  xlen_t  imem_addr;
  instr_t imem_rdata;
  xlen_t  dmem_addr, dmem_wdata, dmem_rdata;
  logic   dmem_re;
  strb_t  dmem_wstrb;
  logic   exc_instr_misaligned, exc_illegal_instr, exc_load_misaligned, exc_store_misaligned;
  logic   imem_fault, dmem_fault;
  xlen_t  mtime;
  instr_t instr;

  rvfi_t rvfi [1];

  xlen_t       tohost_addr, console_addr, roi_addr;
  logic        has_console, has_roi;
  int unsigned max_cycles;
  int unsigned cycle;
  int          commitlog_fd;
  string       stats_path;
  int unsigned instret, roi_cycles, roi_instret, roi_start_cycle, roi_start_instret;
  logic        roi_done;
  logic        prev_trap;

  initial begin
    instret     = 0;
    roi_cycles  = 0;
    roi_instret = 0;
    roi_done    = 1'b0;
    prev_trap   = 1'b0;
  end

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  morae_single_cycle_core #(
    .ResetVector (MemBase),
    .HartId      ('0),
    .ExtA        (ExtA),
    .ExtB        (ExtB),
    .ExtC        (ExtC),
    .ExtZicsr    (ExtZicsr)
  ) u_core (
    .clk_i                  (clk),
    .rst_ni                 (rst_n),
    .imem_addr_o            (imem_addr),
    .imem_rdata_i           (imem_rdata),
    .imem_fault_i           (imem_fault),
    .dmem_addr_o            (dmem_addr),
    .dmem_re_o              (dmem_re),
    .dmem_wdata_o           (dmem_wdata),
    .dmem_wstrb_o           (dmem_wstrb),
    .dmem_rdata_i           (dmem_rdata),
    .dmem_fault_i           (dmem_fault),
    .mtime_i                (mtime),
    .rvfi                   (rvfi),
    .exc_instr_misaligned_o (exc_instr_misaligned),
    .exc_illegal_instr_o    (exc_illegal_instr),
    .exc_load_misaligned_o  (exc_load_misaligned),
    .exc_store_misaligned_o (exc_store_misaligned)
  );

  morae_mem #(
    .Base      (MemBase),
    .SizeBytes (MemSizeBytes)
  ) u_mem (
    .clk_i        (clk),
    .imem_addr_i  (imem_addr),
    .imem_rdata_o (imem_rdata),
    .imem_fault_o (imem_fault),
    .dmem_addr_i  (dmem_addr),
    .dmem_wdata_i (dmem_wdata),
    .dmem_wstrb_i (dmem_wstrb),
    .dmem_rdata_o (dmem_rdata),
    .dmem_fault_o (dmem_fault)
  );

  assign instr = imem_rdata;

  function automatic string instr_str(instr_t i);
    return (i[1:0] == 2'b11) ? $sformatf("%08h", i) : $sformatf("%04h", i[15:0]);
  endfunction

  function automatic string csr_name(csr_addr_e addr);
    string name;
    if (addr inside {[CSR_MHPMCOUNTER3:CSR_MHPMCOUNTER31]})
      return $sformatf("mhpmcounter%0d", addr - CSR_MCYCLE);
    if (addr inside {[CSR_MHPMEVENT3:CSR_MHPMEVENT31]})
      return $sformatf("mhpmevent%0d", addr - CSR_MCOUNTINHIBIT);
    name = addr.name();
    return name.substr(4, name.len() - 1).tolower();
  endfunction

  task automatic log_commit(rvfi_t c);
    string s;
    xlen_t wdata;
    if (!c.valid || c.trap || commitlog_fd == 0) return;
    s = $sformatf("core   0: 3 0x%016h (0x%s)", c.pc_rdata, instr_str(c.insn));
    if (c.rd_addr != '0) s = {s, $sformatf(" x%0d 0x%016h", c.rd_addr, c.rd_wdata)};
    if (c.csr_write)
      s = {s, $sformatf(" c%0d_%s 0x%016h", c.csr_addr, csr_name(c.csr_addr), c.csr_wdata)};
    if (c.mem_rmask != '0) s = {s, $sformatf(" mem 0x%016h", c.mem_addr)};
    if (c.mem_wmask != '0) begin
      wdata = c.mem_wdata >> {c.mem_addr[BYTE_OFFSET_W-1:0], 3'b000};
      unique case ($countones(c.mem_wmask))
        1:       s = {s, $sformatf(" mem 0x%016h 0x%02h", c.mem_addr, wdata[7:0])};
        2:       s = {s, $sformatf(" mem 0x%016h 0x%04h", c.mem_addr, wdata[15:0])};
        4:       s = {s, $sformatf(" mem 0x%016h 0x%08h", c.mem_addr, wdata[31:0])};
        default: s = {s, $sformatf(" mem 0x%016h 0x%016h", c.mem_addr, wdata)};
      endcase
    end
    $fdisplay(commitlog_fd, "%s", s);
  endtask

  task automatic observe_rvfi(logic valid, logic trap, xlen_t addr, strb_t wmask, xlen_t wdata);
    if (!valid || trap) return;
    instret++;
    if (wmask == '0) return;
    if (has_console && addr == console_addr)
      $write("%c", 8'(wdata >> {addr[BYTE_OFFSET_W-1:0], 3'b000}));
    if (has_roi && addr == roi_addr) begin
      if (wdata[8*addr[BYTE_OFFSET_W-1:0]]) begin
        roi_start_cycle   = cycle;
        roi_start_instret = instret;
      end else begin
        roi_cycles  += cycle - roi_start_cycle;
        roi_instret += instret - roi_start_instret;
        roi_done     = 1'b1;
      end
    end
  endtask

  task automatic write_stats();
    int fd;
    if (stats_path == "") return;
    fd = $fopen(stats_path, "w");
    $fwrite(fd, "{\"cycles\": %0d, \"instret\": %0d, \"cpi\": %0.6f, \"roi\": ",
            cycle, instret, real'(cycle) / real'(instret));
    if (roi_done)
      $fwrite(fd, "{\"cycles\": %0d, \"instret\": %0d, \"cpi\": %0.6f}}\n",
              roi_cycles, roi_instret, real'(roi_cycles) / real'(roi_instret));
    else
      $fwrite(fd, "null}\n");
    $fclose(fd);
  endtask

  initial begin
    string path;
    if ($value$plusargs("commitlog=%s", path)) commitlog_fd = $fopen(path, "w");
    if (!$value$plusargs("tohost=%h", tohost_addr)) $fatal(1, "missing +tohost=<addr>");
    has_console = $value$plusargs("console=%h", console_addr);
    has_roi     = $value$plusargs("roi=%h", roi_addr);
    if (!$value$plusargs("max_cycles=%d", max_cycles)) max_cycles = 100000;
    if (!$value$plusargs("stats=%s", stats_path)) stats_path = "";
    if ($value$plusargs("trace=%s", path)) begin
      $dumpfile(path);
      $dumpvars(0, tb_top);
    end
    rst_n = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) mtime <= '0;
    else        mtime <= mtime + 1;
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cycle <= 1;
    end else begin
      cycle <= cycle + 1;
      if (!ExtZicsr) begin
        if (imem_fault) $fatal(1, "fetch outside memory: pc=%016h", imem_addr);
        if (instr == 32'h00000073) $fatal(1, "ecall: pc=%016h", imem_addr);
        if (instr == 32'h00100073 || instr[15:0] == 16'h9002)
          $fatal(1, "ebreak: pc=%016h inst=%s", imem_addr, instr_str(instr));
        if (exc_illegal_instr)
          $fatal(1, "illegal instruction: pc=%016h inst=%s", imem_addr, instr_str(instr));
        if (exc_instr_misaligned)
          $fatal(1, "misaligned jump target: pc=%016h", imem_addr);
        if (exc_load_misaligned || exc_store_misaligned)
          $fatal(1, "misaligned access: pc=%016h addr=%016h", imem_addr, dmem_addr);
        if ((dmem_re || dmem_wstrb != '0) && dmem_fault)
          $fatal(1, "data access outside memory: pc=%016h addr=%016h", imem_addr, dmem_addr);
      end
      foreach (rvfi[i]) begin
        if (rvfi[i].valid && rvfi[i].trap && prev_trap)
          $fatal(1, "trap at trap handler entry: pc=%016h", rvfi[i].pc_rdata);
        if (rvfi[i].valid) prev_trap <= rvfi[i].trap;
        log_commit(rvfi[i]);
        observe_rvfi(rvfi[i].valid, rvfi[i].trap, rvfi[i].mem_addr, rvfi[i].mem_wmask,
                     rvfi[i].mem_wdata);
        if (rvfi[i].valid && rvfi[i].mem_wmask != '0 && rvfi[i].mem_addr == tohost_addr) begin
          if (commitlog_fd != 0) $fclose(commitlog_fd);
          if (rvfi[i].mem_wdata[31:0] == 32'd1) begin
            $display("PASS (%0d cycles, %0d instret)", cycle, instret);
            if (roi_done) $display("ROI: %0d cycles, %0d instret", roi_cycles, roi_instret);
            write_stats();
            $finish;
          end else begin
            $fatal(1, "FAIL: test %0d (pc=%016h)", rvfi[i].mem_wdata[31:0] >> 1,
                   rvfi[i].pc_rdata);
          end
        end
      end
      if (cycle >= max_cycles) $fatal(1, "TIMEOUT after %0d cycles (pc=%016h)", cycle, imem_addr);
    end
  end

endmodule

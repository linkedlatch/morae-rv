CORE    ?= single_cycle
TEST    ?= smoke
CONFIG  ?= sc_max
DISABLE ?=

# Extension groups in each configuration. DISABLE turns groups off for experiments.
EXTS_sc_max := A B C Zicsr

ifeq ($(EXTS_$(CONFIG)),)
$(error unknown CONFIG '$(CONFIG)')
endif
ifneq ($(filter-out $(EXTS_$(CONFIG)),$(DISABLE)),)
$(error DISABLE must be in '$(EXTS_$(CONFIG))')
endif

EXTS           := $(filter-out $(DISABLE),$(EXTS_$(CONFIG)))
empty          :=
space          := $(empty) $(empty)
VARIANT_SUFFIX := $(subst $(space),,$(patsubst %,_no%,$(sort $(DISABLE))))
VARIANT        := $(CONFIG)$(VARIANT_SUFFIX)

# $(1): extension group, $(2): value when on, $(3): value when off
if_ext = $(if $(filter $(1),$(EXTS)),$(2),$(3))

ISA        := rv64i$(call if_ext,A,a)$(call if_ext,C,c)$(call if_ext,Zicsr,_zicsr_zicntr_zihpm)$\
              _zifencei_zihintntl_zihintpause_zimop_zicbom_zicbop$(call if_ext,A,_zawrs)$\
              $(call if_ext,B,_zba_zbb_zbs_zicond)$(call if_ext,C,_zcb_zcmop)
EXT_PARAMS := ExtA=$(call if_ext,A,1,0) ExtB=$(call if_ext,B,1,0) ExtC=$(call if_ext,C,1,0) \
              ExtZicsr=$(call if_ext,Zicsr,1,0)

RISCV_PREFIX ?= riscv64-unknown-elf-
CC      := $(RISCV_PREFIX)gcc
OBJCOPY := $(RISCV_PREFIX)objcopy
NM      := $(RISCV_PREFIX)nm
OBJDUMP := $(RISCV_PREFIX)objdump

MEM_BASE := 0x80000000
MEM_SIZE := 0x100000
MARCH    := rv64i_zicsr
MABI     := lp64

BUILD  := build
SW_DIR := $(BUILD)/sw/$(VARIANT)
PKG    := rtl/common/morae_pkg.sv
RTL    := $(PKG) $(filter-out $(PKG),$(wildcard rtl/common/*.sv)) $(wildcard rtl/cores/$(CORE)/*.sv)
TB     := tb/morae_mem.sv tb/tb_top.sv
SIM    := $(BUILD)/$(CORE)/$(VARIANT)/Vtb_top

MEM_PARAMS := -GMemBase="64'h$(MEM_BASE:0x%=%)" -GMemSizeBytes="32'h$(MEM_SIZE:0x%=%)"

# Homebrew (Apple Silicon) headers/libs are not on the default compiler path.
BREW_PREFIX := $(shell brew --prefix 2>/dev/null)
ifneq ($(BREW_PREFIX),)
VFLAGS += -CFLAGS -I$(BREW_PREFIX)/include -LDFLAGS -L$(BREW_PREFIX)/lib
endif

ELF := $(SW_DIR)/$(TEST).elf
HEX := $(SW_DIR)/$(TEST).hex

NEG_DIR   := sw/tests/negative
NEG_ALL   := $(basename $(notdir $(wildcard $(NEG_DIR)/*.S)))
NEG_TRAP  := $(filter-out fail timeout trap_%,$(NEG_ALL))
NEG_SKIP  := $(call if_ext,C,jump_misaligned,c_%) $(call if_ext,Zicsr,$(NEG_TRAP),trap_%)
NEG_TESTS := $(filter-out $(NEG_SKIP),$(NEG_ALL))
NEG_ELFS  := $(NEG_TESTS:%=$(SW_DIR)/negative/%.elf)
NEG_HEXES := $(NEG_ELFS:.elf=.hex)

RVT_DIR      := sw/riscv-tests/isa
RVT_SUITES   ?= rv64ui $(call if_ext,C,rv64uc) $(call if_ext,A,rv64ua) \
                $(call if_ext,B,rv64uzba rv64uzbb rv64uzbs rv64uzicond) $(call if_ext,Zicsr,rv64mi)
RVT_SKIP     := rv64ui/ma_data rv64mi/breakpoint rv64mi/pmpaddr rv64mi/ma_fetch
RVT_TESTS    := $(filter-out $(RVT_SKIP),$(foreach s,$(RVT_SUITES),$(patsubst $(RVT_DIR)/%.S,%,$(wildcard $(RVT_DIR)/$(s)/*.S))))
MARCH_rv64ui := rv64i_zifencei
MARCH_rv64uc := rv64ic
MARCH_rv64ua := rv64ia
MARCH_rv64uzba    := rv64i_zba
MARCH_rv64uzbb    := rv64i_zbb
MARCH_rv64uzbs    := rv64i_zbs
MARCH_rv64uzicond := rv64i_zicond
MARCH_rv64mi := rv64i_zicsr_zicntr_zifencei
ENV_DIR      := sw/env
ENV_DIR_P    := sw/riscv-tests/env/p
ENV_rv64mi   := $(ENV_DIR_P)

TRAP_DIR   := sw/tests/trap
TRAP_SKIP  := $(call if_ext,C,trap/jump_misaligned,trap/illegal_compressed) $(call if_ext,A,,trap/atomic)
TRAP_TESTS := $(call if_ext,Zicsr,$(filter-out $(TRAP_SKIP),$(patsubst sw/tests/%.S,%,$(wildcard $(TRAP_DIR)/*.S))))

EXT_DIR    := sw/tests/ext
EXT_SKIP   := $(call if_ext,C,,ext/zcb)
EXT_TESTS  := $(filter-out $(EXT_SKIP),$(patsubst sw/tests/%.S,%,$(wildcard $(EXT_DIR)/*.S)))

OWN_SKIP   := $(call if_ext,C,,compressed)
TESTS      := $(filter-out $(OWN_SKIP),$(basename $(notdir $(wildcard sw/tests/*.S)))) \
              $(EXT_TESTS) $(TRAP_TESTS) $(RVT_TESTS)
TEST_ELFS  := $(TESTS:%=$(SW_DIR)/%.elf)
TEST_HEXES := $(TEST_ELFS:.elf=.hex)

RT_DIR        := sw/rt
CM_DIR        := sw/coremark
EMB_DIR       := sw/embench-iot
RVT_BENCH_DIR := sw/riscv-tests/benchmarks
BENCH_MARCH   := $(ISA)
BENCH_CFLAGS  := -O2
CM_ITERATIONS ?= 1
EMBENCH       := aha-mont64 crc32 huffbench matmult-int nettle-aes nettle-sha256 nsichneu \
                 picojpeg qrduino sglib-combined slre statemate ud
RVT_BENCHES   := median qsort rsort towers vvadd memcpy multiply dhrystone
BENCHES       := coremark $(EMBENCH) $(RVT_BENCHES)
BENCH_ELFS    := $(BENCHES:%=$(SW_DIR)/bench/%.elf)
BENCH_HEXES   := $(BENCH_ELFS:.elf=.hex)
BENCH_LIBDIRS := $(dir $(shell $(CC) -march=rv64imac -mabi=$(MABI) -print-libgcc-file-name) \
                       $(shell $(CC) -march=rv64imac -mabi=$(MABI) -print-file-name=libc.a))
BENCH_CC       = $(CC) -march=$(BENCH_MARCH) -mabi=$(MABI) -mcmodel=medany $(BENCH_CFLAGS) \
                 -nostdlib -I $(RT_DIR) -T sw/link.ld \
                 -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) -Wl,--no-warn-rwx-segments
BENCH_LIBS    := $(BENCH_LIBDIRS:%=-L%) -lc -lgcc
CM_SRCS       := $(addprefix $(CM_DIR)/,core_list_join.c core_main.c core_matrix.c core_state.c core_util.c) \
                 sw/bench/coremark/core_portme.c
EMB_SRCS      := $(EMB_DIR)/support/main.c $(EMB_DIR)/support/beebsc.c sw/bench/embench/boardsupport.c
RVT_BENCH_CFLAGS := -std=gnu99 -DPREALLOCATE=1 -Wno-implicit-int -Wno-implicit-function-declaration
RT_SRCS       := $(RT_DIR)/crt0.S $(RT_DIR)/lib.c $(RT_DIR)/printf.c
RT_DEPS       := $(RT_SRCS) $(RT_DIR)/morae.h sw/link.ld Makefile

isa_check = $(OBJDUMP) -d $(1) | awk -F'\t' 'NF >= 3 { split($$2, e, " "); split($$3, m, " "); \
	if ((m[1] ~ /^(mul|div|rem|amo|lr\.|sc\.|csr|f)/ && m[1] !~ /^fence/) \
		$(call if_ext,C,,|| length(e[1]) == 4)) { print; bad = 1 } } END { exit bad }'

SPIKE      ?= spike
SPIKE_ISA  := $(ISA)
SPIKE_ARGS := --isa=$(SPIKE_ISA) --priv=m --pmpregions=0 --triggers=0 -m$(MEM_BASE):$(MEM_SIZE)
MAX_CYCLES ?= 100000000

STA        ?= sta
LIB_URL    := https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/5d5989f675a395269150ddaa589afc99b3d52696/flow/platforms/nangate45/lib/NangateOpenCellLibrary_typical.lib
LIB_SHA    := 8d540a4d4cf6d09d27c87ad067857a9c0c2eeb023ab7a56e058cd3113db4e9b1
LIB        := $(BUILD)/lib/NangateOpenCellLibrary_typical.lib
MEM_LIB    := syn/morae_mem.lib
SYN_TOP    := morae_$(CORE)_syn
SYN_DIR    := $(BUILD)/syn/$(CORE)/$(VARIANT)
STA_PERIOD := 10
SYN_ENV     = LIB=$(LIB) MEM_LIB=$(MEM_LIB) TOP=$(SYN_TOP) OUT=$(SYN_DIR) PERIOD=$(STA_PERIOD)
VENV       := $(BUILD)/venv

syms = $$($(NM) $(1) | awk '$$3 ~ /^(tohost|console|roi)$$/ { printf "+%s=%s ", $$3, $$1 }')

# $(1): test path without extension
sim   = $(SIM) +hex=$(1).hex $(call syms,$(1).elf) +max_cycles=$(MAX_CYCLES)
check = rm -f $(1).commit.log $(1).spike.log; mkfifo $(1).commit.log $(1).spike.log; \
	$(call sim,$(1)) +commitlog=$(1).commit.log </dev/null >$(1).sim.log 2>&1 & sim_pid=$$!; \
	$(SPIKE) $(SPIKE_ARGS) --log-commits --log=$(1).spike.log $(1).elf >/dev/null 2>&1 & spike_pid=$$!; \
	python3 scripts/cmp_commit.py $(1).commit.log $(1).spike.log; cmp_rc=$$?; \
	wait $$sim_pid; sim_rc=$$?; kill $$spike_pid 2>/dev/null; rm -f $(1).commit.log $(1).spike.log; \
	cat $(1).sim.log; [ $$cmp_rc = 0 ] && [ $$sim_rc = 0 ]

.PHONY: run wave cmp stats tests bench negative lint synth suite plot clean
.DELETE_ON_ERROR:

run: $(SIM) $(ELF) $(HEX)
	$(call sim,$(SW_DIR)/$(TEST))

wave: $(SIM) $(ELF) $(HEX)
	$(call sim,$(SW_DIR)/$(TEST)) +trace=$(SW_DIR)/$(TEST).fst

cmp: $(SIM) $(ELF) $(HEX)
	$(call check,$(SW_DIR)/$(TEST))

stats: $(SIM) $(ELF) $(HEX)
	$(call sim,$(SW_DIR)/$(TEST)) +stats=$(SW_DIR)/$(TEST).$(CORE).json </dev/null

suite:
	python3 scripts/run_suite.py --cores $(CORE) --set A$(VARIANT_SUFFIX)

plot: $(VENV)/bin/python
	$(VENV)/bin/python scripts/plot.py results/A.csv $(BUILD)/plots

$(VENV)/bin/python:
	python3 -m venv $(VENV)
	$(VENV)/bin/pip install -q matplotlib

print-%:
	@echo $($*)

negative: $(SIM) $(NEG_ELFS) $(NEG_HEXES)
	@fail=0; for t in $(NEG_TESTS); do \
		exp=$$(sed -n "s/^$$t //p" $(NEG_DIR)/expected.txt); \
		out=$$($(SIM) +hex=$(SW_DIR)/negative/$$t.hex \
			$(call syms,$(SW_DIR)/negative/$$t.elf) +max_cycles=50 2>&1 </dev/null); \
		if [ -n "$$exp" ] && printf '%s\n' "$$out" | grep -qF -- "$$exp"; then \
			echo "ok   $$t"; \
		else \
			echo "FAIL $$t: expected '$$exp'"; printf '%s\n' "$$out"; fail=1; \
		fi; \
	done; exit $$fail

tests: $(SIM) $(TEST_ELFS) $(TEST_HEXES)
	@fail=0; for t in $(TESTS); do \
		if out=$$($(call check,$(SW_DIR)/$$t) 2>&1); then \
			echo "ok   $$t"; \
		else \
			echo "FAIL $$t"; printf '%s\n' "$$out"; fail=1; \
		fi; \
	done; exit $$fail

bench: $(SIM) $(BENCH_ELFS) $(BENCH_HEXES)
	@fail=0; for t in $(BENCHES); do \
		case $$t in coremark) exp='Correct operation validated';; *) exp=PASS;; esac; \
		if out=$$($(call check,$(SW_DIR)/bench/$$t) 2>&1) && printf '%s\n' "$$out" | grep -qF -- "$$exp"; then \
			echo "ok   $$t: $$(printf '%s\n' "$$out" | grep '^ROI')"; \
		else \
			echo "FAIL $$t"; printf '%s\n' "$$out" | tail -20; fail=1; \
		fi; \
	done; exit $$fail

$(SIM): $(RTL) $(TB) Makefile
	mkdir -p $(dir $@)
	verilator --binary --timing --trace-fst +define+RVFI $(VFLAGS) $(MEM_PARAMS) $(EXT_PARAMS:%=-G%) \
		--top-module tb_top -Mdir $(dir $@) $(RTL) $(TB)

lint:
	verilator --lint-only -Wall --timing +define+RVFI $(MEM_PARAMS) $(EXT_PARAMS:%=-G%) \
		--top-module tb_top $(RTL) $(TB)
	verilator --lint-only -Wall -GResetVector="64'h$(MEM_BASE:0x%=%)" -GHartId="64'h0" $(EXT_PARAMS:%=-G%) \
		--top-module morae_$(CORE)_core $(RTL)

synth: $(SYN_DIR)/timing.json
	@cat $(SYN_DIR)/timing.json; grep "Chip area" $(SYN_DIR)/area.txt

$(LIB):
	mkdir -p $(dir $@)
	curl -fsSL $(LIB_URL) -o $@.tmp
	echo "$(LIB_SHA)  $@.tmp" | shasum -a 256 -c - >/dev/null
	mv $@.tmp $@

$(SYN_DIR)/rtl.v: $(RTL) syn/$(SYN_TOP).sv Makefile
	mkdir -p $(dir $@)
	sv2v $(RTL) syn/$(SYN_TOP).sv > $@

$(SYN_DIR)/netlist.v: $(SYN_DIR)/rtl.v $(LIB) $(MEM_LIB) syn/synth.tcl syn/abc.script
	$(SYN_ENV) RESET_VECTOR="64'h$(MEM_BASE:0x%=%)" EXT_PARAMS="$(EXT_PARAMS)" yosys -q -l $(SYN_DIR)/yosys.log -c syn/synth.tcl

$(SYN_DIR)/timing.json: $(SYN_DIR)/netlist.v syn/sta.tcl
	$(SYN_ENV) $(STA) -no_init -no_splash -exit syn/sta.tcl > $(SYN_DIR)/sta.log

$(NEG_ELFS): $(NEG_DIR)/common.h

$(SW_DIR)/trap/%.elf: $(TRAP_DIR)/%.S $(TRAP_DIR)/trap_test.h $(ENV_DIR_P)/riscv_test.h sw/link.ld Makefile
	mkdir -p $(dir $@)
	$(CC) -march=$(MARCH_rv64mi) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-I $(ENV_DIR_P) -I $(RVT_DIR)/macros/scalar \
		-T sw/link.ld -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) \
		-Wl,--no-warn-rwx-segments -o $@ $<

$(SW_DIR)/ext/%.elf: $(EXT_DIR)/%.S $(ENV_DIR)/riscv_test.h sw/link.ld Makefile
	mkdir -p $(dir $@)
	$(CC) -march=$(ISA) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-I $(ENV_DIR) -I $(RVT_DIR)/macros/scalar \
		-T sw/link.ld -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) \
		-Wl,--no-warn-rwx-segments -o $@ $<

$(SW_DIR)/%.elf: sw/tests/%.S sw/link.ld Makefile
	mkdir -p $(dir $@)
	$(CC) -march=$(MARCH) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-T sw/link.ld -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) \
		-Wl,--no-warn-rwx-segments -o $@ $<

$(SW_DIR)/rv64%.elf: $(RVT_DIR)/rv64%.S $(ENV_DIR)/riscv_test.h $(ENV_DIR_P)/riscv_test.h sw/link.ld Makefile
	mkdir -p $(dir $@)
	$(CC) -march=$(MARCH_$(patsubst %/,%,$(dir rv64$*))) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-I $(or $(ENV_$(patsubst %/,%,$(dir rv64$*))),$(ENV_DIR)) -I $(RVT_DIR)/macros/scalar \
		-T sw/link.ld -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) \
		-Wl,--no-warn-rwx-segments -o $@ $<

$(SW_DIR)/bench/coremark.elf: $(CM_SRCS) sw/bench/coremark/core_portme.h $(RT_DEPS)
	mkdir -p $(dir $@)
	$(BENCH_CC) -I sw/bench/coremark -I $(CM_DIR) -DITERATIONS=$(CM_ITERATIONS) -DFLAGS_STR='"$(BENCH_CFLAGS)"' \
		-o $@ $(RT_SRCS) $(CM_SRCS) $(BENCH_LIBS)
	$(call isa_check,$@)

.SECONDEXPANSION:
$(RVT_BENCHES:%=$(SW_DIR)/bench/%.elf): $(SW_DIR)/bench/%.elf: $$(wildcard $(RVT_BENCH_DIR)/$$*/*.c) \
		sw/bench/riscv-tests/port.c sw/bench/riscv-tests/encoding.h $(RT_DEPS)
	mkdir -p $(dir $@)
	$(BENCH_CC) $(RVT_BENCH_CFLAGS) -I sw/bench/riscv-tests -I $(RVT_BENCH_DIR)/common -I $(RVT_BENCH_DIR)/$* \
		-o $@ $(RT_SRCS) $(filter $(RVT_BENCH_DIR)/% sw/bench/%.c,$^) $(BENCH_LIBS)
	$(call isa_check,$@)

$(SW_DIR)/bench/%.elf: $$(wildcard $(EMB_DIR)/src/$$*/*.c) $(EMB_SRCS) sw/bench/embench/boardsupport.h $(RT_DEPS)
	mkdir -p $(dir $@)
	$(BENCH_CC) -DHAVE_BOARDSUPPORT_H -I sw/bench/embench -I $(EMB_DIR)/support -I $(EMB_DIR)/src/$* \
		-o $@ $(RT_SRCS) $(filter $(EMB_DIR)/% sw/bench/%.c,$^) $(BENCH_LIBS)
	$(call isa_check,$@)

$(SW_DIR)/%.hex: $(SW_DIR)/%.elf
	$(OBJCOPY) -O verilog --verilog-data-width 8 --change-addresses -$(MEM_BASE) $< $@

clean:
	rm -rf $(BUILD)

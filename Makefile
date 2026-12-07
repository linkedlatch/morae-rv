CORE ?= sc
TEST ?= smoke

RISCV_PREFIX ?= riscv64-unknown-elf-
CC      := $(RISCV_PREFIX)gcc
OBJCOPY := $(RISCV_PREFIX)objcopy
NM      := $(RISCV_PREFIX)nm

MEM_BASE := 0x80000000
MEM_SIZE := 0x100000
MARCH    := rv64i
MABI     := lp64

BUILD := build
PKG   := rtl/common/morae_pkg.sv
RTL   := $(PKG) $(filter-out $(PKG),$(wildcard rtl/common/*.sv)) $(wildcard rtl/cores/$(CORE)/*.sv)
TB    := tb/morae_mem.sv tb/tb_top.sv
SIM   := $(BUILD)/$(CORE)/Vtb_top

MEM_PARAMS := -GMEM_BASE="64'h$(MEM_BASE:0x%=%)" -GMEM_SIZE="32'h$(MEM_SIZE:0x%=%)"

# Homebrew (Apple Silicon) headers/libs are not on the default compiler path.
BREW_PREFIX := $(shell brew --prefix 2>/dev/null)
ifneq ($(BREW_PREFIX),)
VFLAGS += -CFLAGS -I$(BREW_PREFIX)/include -LDFLAGS -L$(BREW_PREFIX)/lib
endif

ELF := $(BUILD)/sw/$(TEST).elf
HEX := $(BUILD)/sw/$(TEST).hex

NEG_DIR   := sw/tests/negative
NEG_TESTS := $(basename $(notdir $(wildcard $(NEG_DIR)/*.S)))
NEG_ELFS  := $(NEG_TESTS:%=$(BUILD)/sw/negative/%.elf)
NEG_HEXES := $(NEG_ELFS:.elf=.hex)

RVT_DIR      := sw/riscv-tests/isa
RVT_SUITES   ?= rv64ui rv64uc
RVT_SKIP     := rv64ui/ma_data
RVT_TESTS    := $(filter-out $(RVT_SKIP),$(foreach s,$(RVT_SUITES),$(patsubst $(RVT_DIR)/%.S,%,$(wildcard $(RVT_DIR)/$(s)/*.S))))
MARCH_rv64ui := rv64i_zifencei
MARCH_rv64uc := rv64ic

TESTS      := $(basename $(notdir $(wildcard sw/tests/*.S))) $(RVT_TESTS)
TEST_ELFS  := $(TESTS:%=$(BUILD)/sw/%.elf)
TEST_HEXES := $(TEST_ELFS:.elf=.hex)

SPIKE     ?= spike
SPIKE_ISA := rv64ic_zifencei

tohost = $$($(NM) $(1) | awk '$$3 == "tohost" { print $$1 }')

# $(1): test path without extension
sim   = $(SIM) +hex=$(1).hex +tohost=$(call tohost,$(1).elf)
check = rm -f $(1).commit.log $(1).spike.log; mkfifo $(1).commit.log $(1).spike.log; \
	$(call sim,$(1)) +commitlog=$(1).commit.log </dev/null >$(1).sim.log 2>&1 & p=$$!; \
	$(SPIKE) --isa=$(SPIKE_ISA) -m$(MEM_BASE):$(MEM_SIZE) --log-commits --log=$(1).spike.log $(1).elf >/dev/null 2>&1 & q=$$!; \
	python3 scripts/cmp_commit.py $(1).commit.log $(1).spike.log; c=$$?; \
	wait $$p; s=$$?; kill $$q 2>/dev/null; rm -f $(1).commit.log $(1).spike.log; \
	cat $(1).sim.log; [ $$c = 0 ] && [ $$s = 0 ]

.PHONY: run wave cmp tests negative lint clean

run: $(SIM) $(ELF) $(HEX)
	$(call sim,$(BUILD)/sw/$(TEST))

wave: $(SIM) $(ELF) $(HEX)
	$(call sim,$(BUILD)/sw/$(TEST)) +trace=$(BUILD)/sw/$(TEST).fst

cmp: $(SIM) $(ELF) $(HEX)
	$(call check,$(BUILD)/sw/$(TEST))

negative: $(SIM) $(NEG_ELFS) $(NEG_HEXES)
	@fail=0; for t in $(NEG_TESTS); do \
		exp=$$(sed -n "s/^$$t //p" $(NEG_DIR)/expected.txt); \
		out=$$($(SIM) +hex=$(BUILD)/sw/negative/$$t.hex \
			+tohost=$(call tohost,$(BUILD)/sw/negative/$$t.elf) +max_cycles=50 2>&1 </dev/null); \
		if [ -n "$$exp" ] && printf '%s\n' "$$out" | grep -qF -- "$$exp"; then \
			echo "ok   $$t"; \
		else \
			echo "FAIL $$t: expected '$$exp'"; printf '%s\n' "$$out"; fail=1; \
		fi; \
	done; exit $$fail

tests: $(SIM) $(TEST_ELFS) $(TEST_HEXES)
	@fail=0; for t in $(TESTS); do \
		if out=$$($(call check,$(BUILD)/sw/$$t) 2>&1); then \
			echo "ok   $$t"; \
		else \
			echo "FAIL $$t"; printf '%s\n' "$$out"; fail=1; \
		fi; \
	done; exit $$fail

$(SIM): $(RTL) $(TB) Makefile
	mkdir -p $(BUILD)/$(CORE)
	verilator --binary --timing --trace-fst $(VFLAGS) $(MEM_PARAMS) \
		--top-module tb_top -Mdir $(BUILD)/$(CORE) $(RTL) $(TB)

lint:
	verilator --lint-only -Wall --timing $(MEM_PARAMS) \
		--top-module tb_top $(RTL) $(TB)

$(NEG_ELFS): $(NEG_DIR)/common.h

$(BUILD)/sw/%.elf: sw/tests/%.S sw/link.ld Makefile
	mkdir -p $(dir $@)
	$(CC) -march=$(MARCH) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-T sw/link.ld -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) \
		-Wl,--no-warn-rwx-segments -o $@ $<

$(BUILD)/sw/rv64%.elf: $(RVT_DIR)/rv64%.S sw/env/riscv_test.h sw/link.ld Makefile
	mkdir -p $(dir $@)
	$(CC) -march=$(MARCH_$(patsubst %/,%,$(dir rv64$*))) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-I sw/env -I $(RVT_DIR)/macros/scalar \
		-T sw/link.ld -Wl,--defsym=MEM_BASE=$(MEM_BASE),--defsym=MEM_SIZE=$(MEM_SIZE) \
		-Wl,--no-warn-rwx-segments -o $@ $<

$(BUILD)/sw/%.hex: $(BUILD)/sw/%.elf
	$(OBJCOPY) -O verilog --verilog-data-width 8 --change-addresses -$(MEM_BASE) $< $@

clean:
	rm -rf $(BUILD)

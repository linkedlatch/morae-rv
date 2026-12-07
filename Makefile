CORE ?= sc
TEST ?= smoke

RISCV_PREFIX ?= riscv64-unknown-elf-
CC      := $(RISCV_PREFIX)gcc
OBJCOPY := $(RISCV_PREFIX)objcopy
NM      := $(RISCV_PREFIX)nm

MEM_BASE := 0x80000000
MARCH    := rv64i
MABI     := lp64

BUILD := build
PKG   := rtl/common/morae_pkg.sv
RTL   := $(PKG) $(filter-out $(PKG),$(wildcard rtl/common/*.sv)) $(wildcard rtl/cores/$(CORE)/*.sv)
TB    := tb/morae_mem.sv tb/tb_top.sv
SIM   := $(BUILD)/$(CORE)/Vtb_top

# Homebrew (Apple Silicon) headers/libs are not on the default compiler path.
BREW_PREFIX := $(shell brew --prefix 2>/dev/null)
ifneq ($(BREW_PREFIX),)
VFLAGS += -CFLAGS -I$(BREW_PREFIX)/include -LDFLAGS -L$(BREW_PREFIX)/lib
endif

ELF := $(BUILD)/sw/$(TEST).elf
HEX := $(BUILD)/sw/$(TEST).hex

.PHONY: run wave lint clean

run: $(SIM) $(HEX)
	$(SIM) +hex=$(HEX) +tohost=$$($(NM) $(ELF) | awk '$$3 == "tohost" { print $$1 }')

wave: $(SIM) $(HEX)
	$(SIM) +hex=$(HEX) +tohost=$$($(NM) $(ELF) | awk '$$3 == "tohost" { print $$1 }') +trace

$(SIM): $(RTL) $(TB)
	mkdir -p $(BUILD)/$(CORE)
	verilator --binary --timing --trace-fst $(VFLAGS) \
		--top-module tb_top -Mdir $(BUILD)/$(CORE) $(RTL) $(TB)

lint:
	verilator --lint-only -Wall --top-module morae_$(CORE)_core $(RTL)

$(ELF): sw/tests/$(TEST).S sw/link.ld
	mkdir -p $(dir $@)
	$(CC) -march=$(MARCH) -mabi=$(MABI) -mcmodel=medany -nostdlib \
		-T sw/link.ld -Wl,--no-warn-rwx-segments -o $@ $<

$(HEX): $(ELF)
	$(OBJCOPY) -O verilog --verilog-data-width 8 --change-addresses -$(MEM_BASE) $< $@

clean:
	rm -rf $(BUILD)

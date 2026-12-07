# morae-rv
RISC-V CPU from scratch

## Layout

```
rtl/common/     shared modules (package, decoder, ALU, regfile, LSU, ...)
rtl/cores/sc/   single-cycle core
tb/             testbench and memory model
sw/             linker script and test programs
```

## Usage

Requires Verilator and a `riscv64-unknown-elf-` toolchain.

```
make run  CORE=sc TEST=smoke   # build and run sw/tests/smoke.S
make wave CORE=sc TEST=smoke   # same, with build/wave.fst
make lint CORE=sc
```

Programs are linked at `0x8000_0000`; the testbench ends the run when the
program writes to the `tohost` symbol (1 = pass, `(n << 1) | 1` = fail test n).

# morae-rv
RISC-V CPU from scratch

## Layout

```
rtl/common/             shared modules (package, RVC expander, decoder, ALU, regfile, LSU, ...)
rtl/cores/single_cycle/ single-cycle core (RV64IAC, B, Zicond, Zcb, Zicsr, M-mode traps)
tb/                     testbench and memory model
sw/rt/                  C runtime (crt0, console and measurement-region helpers)
sw/tests/               own tests; ext/ extension tests, trap/ trap tests, negative/ failure-path tests
sw/bench/               CoreMark, Embench and riscv-tests benchmark ports (sources are submodules in sw/)
syn/                    synthesis and timing scripts, memory timing model
scripts/                commit log comparison, measurement suite, plots
results/                measurement results (CSV)
```

## Requirements

- Verilator, a `riscv64-unknown-elf-` toolchain, Spike, Python 3
- For `synth` and `suite`: Yosys, sv2v, OpenSTA (`sta`)

Clone with `git clone --recursive`, or run `git submodule update --init --recursive` after cloning.

## Usage

```
make run   TEST=smoke             # run sw/tests/smoke.S
make wave  TEST=smoke             # same, writing build/sw/sc_max/smoke.fst
make cmp   TEST=rv64ui/add        # run one program and compare its commits with Spike
make tests                        # own tests and riscv-tests, each compared with Spike
make negative                     # failure-path tests
make bench                        # CoreMark, Embench and riscv-tests benchmarks, each compared with Spike
make run   TEST=bench/coremark    # one benchmark
make lint
make synth CORE=single_cycle      # area, fmax and critical path
make suite CORE=single_cycle      # synthesis + benchmarks -> table and results/A.csv
make plot                         # charts from results/A.csv into build/plots
```

`CONFIG` picks the extensions for the RTL, compiler, Spike and test list. The only
configuration so far is `sc_max` (default): every extension that fits in one cycle.
`DISABLE` turns extension groups (`A`, `B`, `C`, `Zicsr`) off for experiments, for
example `make tests DISABLE=C`. Benchmarks need C because the toolchain's rv64
libraries contain compressed code.

Programs are linked at `0x8000_0000`. The testbench watches the commit stream:
a store to `tohost` ends the run (1 = pass, `(n << 1) | 1` = fail with code n),
a store to `console` prints a character, and stores of 1 and 0 to `roi` mark the
measured region.

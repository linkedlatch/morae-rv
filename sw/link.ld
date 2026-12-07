OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 1M
}

SECTIONS
{
  .text   : { *(.text.init) *(.text .text.*) } > RAM
  .rodata : { *(.rodata .rodata.*) *(.srodata .srodata.*) } > RAM
  .data   : { *(.data .data.*) *(.sdata .sdata.*) } > RAM
  .tohost : ALIGN(64) { *(.tohost) } > RAM
  .bss    : { *(.sbss .sbss.*) *(.bss .bss.*) *(COMMON) } > RAM
  _end = .;
}

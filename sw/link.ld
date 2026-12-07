OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  RAM (rwx) : ORIGIN = MEM_BASE, LENGTH = MEM_SIZE
}

SECTIONS
{
  .text   : { *(.text.init) *(.text .text.*) } > RAM
  .rodata : ALIGN(8) { *(.rodata .rodata.*) *(.srodata .srodata.*) } > RAM
  .data   : ALIGN(8) { *(.data .data.*) *(.sdata .sdata.*) } > RAM
  .tohost : ALIGN(64) { *(.tohost) } > RAM
  .bss    : ALIGN(8) { __bss_start = .; *(.sbss .sbss.*) *(.bss .bss.*) *(COMMON) . = ALIGN(8); } > RAM
  _end = .;
  _stack_top = ORIGIN(RAM) + LENGTH(RAM);
}

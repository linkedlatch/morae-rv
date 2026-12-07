    .section .data
    .balign 8
scratch:
    .space 16

    .section .tohost, "aw", @progbits
    .balign 64
    .globl tohost
tohost:
    .dword 0
    .balign 64
    .globl fromhost
fromhost:
    .dword 0

    .section .text.init
    .globl _start
_start:
    la    x30, tohost
    la    x1, scratch

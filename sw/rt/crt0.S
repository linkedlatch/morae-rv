    .section .text.init
    .globl _start
_start:
    la    sp, _stack_top
    la    t0, __bss_start
    la    t1, _end
1:  bgeu  t0, t1, 2f
    sd    zero, 0(t0)
    addi  t0, t0, 8
    j     1b
2:  li    a0, 0
    li    a1, 0
    call  main

    .globl exit
exit:
    slli  a0, a0, 1
    ori   a0, a0, 1
    la    t0, tohost
    fence
    sd    a0, 0(t0)
3:  j     3b

    .section .tohost, "aw", @progbits
    .align 6
    .globl tohost
tohost:   .dword 0
    .align 6
    .globl fromhost
fromhost: .dword 0
    .align 6
    .globl console
console:  .dword 0
    .globl roi
roi:      .dword 0

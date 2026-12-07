    .option arch, +c

    .section .text.init
    .globl _start
_start:
    la    x30, tohost

    addi  x31, x0, 1
    addi  x5, x0, 0x55
    addi  x8, x0, -8
    .2byte 0x0005
    .2byte 0x0281
    .2byte 0x4015
    .2byte 0x6005
    .2byte 0x8016
    .2byte 0x9016
    .2byte 0x0006
    .2byte 0x0282
    .2byte 0x8001
    .2byte 0x8401
    addi  x6, x0, 0x55
    bne   x5, x6, fail
    addi  x6, x0, -8
    bne   x8, x6, fail

    addi  x31, x0, 2
    la    x6, half_c
    c.jalr x6
link_c:
    jal   x0, fail
    .balign 4
    c.nop
half_c:
    la    x7, link_c
    bne   x1, x7, fail

    addi  x31, x0, 3
    la    x6, half_i
    jalr  x1, 0(x6)
link_i:
    jal   x0, fail
    .balign 4
    c.nop
half_i:
    la    x7, link_i
    bne   x1, x7, fail

    addi  x31, x0, 4
    jal   x0, straddle_start
    .balign 8
straddle_start:
    c.nop
    c.nop
    c.nop
    addi  x9, x0, 1000
    addi  x6, x0, 1000
    bne   x9, x6, fail

    addi  x31, x0, 5
    c.li  x8, 0
    c.beqz x8, half_b
    jal   x0, fail
    .balign 4
    c.nop
half_b:
    c.j   pass
    jal   x0, fail

pass:
    addi  x1, x0, 1
    sw    x1, 0(x30)
pass_loop:
    jal   x0, pass_loop

fail:
    slli  x1, x31, 1
    ori   x1, x1, 1
    sw    x1, 0(x30)
fail_loop:
    jal   x0, fail_loop

    .section .tohost, "aw", @progbits
    .balign 64
    .globl tohost
tohost:
    .dword 0
    .balign 64
    .globl fromhost
fromhost:
    .dword 0

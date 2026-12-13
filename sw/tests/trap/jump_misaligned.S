#include "riscv_test.h"
#include "test_macros.h"
#include "trap_test.h"

RVTEST_RV64M
RVTEST_CODE_BEGIN

        li TESTNUM, 2
        la s0, target
        la s4, 2f
        li ra, 0
1:      jalr ra, 2(s0)
        j fail
2:      li t0, CAUSE_MISALIGNED_FETCH
        bne s5, t0, fail
        addi t0, s0, 2
        bne s6, t0, fail
        la t0, 1b
        bne s7, t0, fail
        bnez ra, fail

        li TESTNUM, 3
        .word 0x00001363
        j 1f
        j fail
1:

        TEST_PASSFAIL

target:
        j fail

TRAP_HANDLER

RVTEST_CODE_END

        .data
RVTEST_DATA_BEGIN

        TEST_DATA

RVTEST_DATA_END

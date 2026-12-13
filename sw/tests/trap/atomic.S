#include "riscv_test.h"
#include "test_macros.h"
#include "trap_test.h"

#define UNMAPPED 0x40000000

RVTEST_RV64M
RVTEST_CODE_BEGIN

        .option arch, +a

        la s0, data
        li s1, UNMAPPED
        li s2, 5

        TEST_TRAP_AT_ADDR(2, CAUSE_MISALIGNED_LOAD, t1, addi t1, s0, 4; lr.d t2, (t1))
        TEST_TRAP_AT_ADDR(3, CAUSE_MISALIGNED_STORE, t1, addi t1, s0, 2; sc.w t2, s2, (t1))
        TEST_TRAP_AT_ADDR(4, CAUSE_MISALIGNED_STORE, t1, addi t1, s0, 4; amoadd.d t2, s2, (t1))
        TEST_TRAP(5, CAUSE_LOAD_ACCESS, UNMAPPED, lr.w t2, (s1))
        TEST_TRAP(6, CAUSE_STORE_ACCESS, UNMAPPED, sc.d t2, s2, (s1))
        TEST_TRAP(7, CAUSE_STORE_ACCESS, UNMAPPED, amoswap.w t2, s2, (s1))

        li TESTNUM, 8
        lr.d t2, (s0)
        la s4, 1f
        .word 0
1:      sc.d t2, s2, (s0)
        beqz t2, fail

        li TESTNUM, 9
        lr.d t2, (s0)
        sd s2, 0(s0)
        sc.d t2, s2, (s0)
        bnez t2, fail

        TEST_PASSFAIL

TRAP_HANDLER

RVTEST_CODE_END

        .data
RVTEST_DATA_BEGIN

        TEST_DATA

        .align 3
data:   .dword 0, 0

RVTEST_DATA_END

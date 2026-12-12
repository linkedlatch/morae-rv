#include "riscv_test.h"
#include "test_macros.h"
#include "trap_test.h"

#define UNMAPPED 0x40000000

RVTEST_RV64M
RVTEST_CODE_BEGIN

        li s0, UNMAPPED

        TEST_TRAP(2, CAUSE_LOAD_ACCESS, UNMAPPED, ld t1, 0(s0))
        TEST_TRAP(3, CAUSE_STORE_ACCESS, UNMAPPED, sd x0, 0(s0))
        TEST_TRAP(4, CAUSE_FETCH_ACCESS, UNMAPPED, jalr x0, 0(s0))
        TEST_TRAP(5, CAUSE_MISALIGNED_LOAD, UNMAPPED + 1, lw t1, 1(s0))
        TEST_TRAP(6, CAUSE_MISALIGNED_STORE, UNMAPPED + 2, sw x0, 2(s0))

        .option arch, +zicbom
        li s1, UNMAPPED + 0x18
        TEST_TRAP(7, CAUSE_STORE_ACCESS, UNMAPPED, cbo.clean (s0))
        TEST_TRAP_AT_ADDR(8, CAUSE_STORE_ACCESS, s1, cbo.flush (s1))
        TEST_TRAP_AT_ADDR(9, CAUSE_STORE_ACCESS, s1, cbo.inval (s1))

        TEST_PASSFAIL

TRAP_HANDLER

RVTEST_CODE_END

        .data
RVTEST_DATA_BEGIN

        TEST_DATA

RVTEST_DATA_END

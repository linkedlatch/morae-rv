#include "riscv_test.h"
#include "test_macros.h"

RVTEST_RV64U
RVTEST_CODE_BEGIN

        la s0, data

        TEST_CASE(2, a0, 0, li a0, -1; mop.r.0 a0, a0)
        TEST_CASE(3, a0, 0, li a0, -1; li a1, 5; mop.rr.7 a0, a1, a1)
        TEST_CASE(4, a0, 5, li a0, 5; mop.r.31 x0, a0)
#ifdef __riscv_zcmop
        TEST_CASE(5, ra, 7, li ra, 7; c.mop.1)
        TEST_CASE(6, a0, 6, c.mop.3; mv a0, gp)
        TEST_CASE(7, a5, 9, li a5, 9; c.mop.15)
#endif

        TEST_CASE(8, a0, 42, li a0, 42; pause)
        TEST_CASE(9, a0, 42, li a0, 42; ntl.p1; ntl.pall; ntl.s1; ntl.all)
#ifdef __riscv_compressed
        TEST_CASE(10, a0, 42, li a0, 42; c.ntl.p1; c.ntl.pall; c.ntl.s1; c.ntl.all)
#endif
#ifdef __riscv_zawrs
        TEST_CASE(11, a0, 42, li a0, 42; wrs.nto; wrs.sto)
#endif

        TEST_CASE(12, a0, 42, li a0, 42; prefetch.i 0(s0); prefetch.r 32(s0); prefetch.w -32(s0))
        TEST_CASE(13, a1, 0x55, li a0, 0x55; sd a0, 0(s0); cbo.clean (s0); ld a1, 0(s0))
        TEST_CASE(14, a1, 0x55, cbo.flush (s0); ld a1, 0(s0))
        TEST_CASE(15, a1, 0x55, cbo.inval (s0); ld a1, 0(s0))

        TEST_PASSFAIL

RVTEST_CODE_END

        .data
RVTEST_DATA_BEGIN

        TEST_DATA

        .align 6
data:   .dword 0

RVTEST_DATA_END

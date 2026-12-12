#include "riscv_test.h"
#include "test_macros.h"

RVTEST_RV64U
RVTEST_CODE_BEGIN

        la s0, load_data
        la s1, store_data

        TEST_CASE(2, a0, 0x81, c.lbu a0, 0(s0))
        TEST_CASE(3, a0, 0xfe, c.lbu a0, 3(s0))
        TEST_CASE(4, a0, 0x7f81, c.lhu a0, 0(s0))
        TEST_CASE(5, a0, 0xfe02, c.lhu a0, 2(s0))
        TEST_CASE(6, a0, 0x7f81, c.lh a0, 0(s0))
        TEST_CASE(7, a0, 0xfffffffffffffe02, c.lh a0, 2(s0))

        TEST_CASE(8, a1, 0x00340000, li a0, 0x1234; c.sb a0, 2(s1); ld a1, 0(s1))
        TEST_CASE(9, a1, 0x0034abcd, li a0, 0x5678abcd; c.sh a0, 0(s1); ld a1, 0(s1))
        TEST_CASE(10, a1, 0xffffffffff34abcd, li a0, -1; c.sb a0, 3(s1); lw a1, 0(s1))
        TEST_CASE(11, a1, 0x1111abcd, li a0, 0x1111; c.sh a0, 2(s1); ld a1, 0(s1))

        TEST_CASE(12, a0, 0xef, li a0, 0x0123456789abcdef; c.zext.b a0)
        TEST_CASE(13, a0, 0xfedcba9876543210, li a0, 0x0123456789abcdef; c.not a0)
        TEST_CASE(14, s1, -1, li s1, 0; c.not s1)
#ifdef __riscv_zbb
        TEST_CASE(15, a0, 0xffffffffffffffef, li a0, 0x0123456789abcdef; c.sext.b a0)
        TEST_CASE(16, a0, 0x7f, li a0, 0x7f7f; c.sext.b a0)
        TEST_CASE(17, a0, 0xcdef, li a0, 0x0123456789abcdef; c.zext.h a0)
        TEST_CASE(18, a0, 0xffffffffffffcdef, li a0, 0x0123456789abcdef; c.sext.h a0)
        TEST_CASE(19, a0, 0x7f7f, li a0, 0x7f7f; c.sext.h a0)
#endif
#ifdef __riscv_zba
        TEST_CASE(20, a0, 0x89abcdef, li a0, 0x0123456789abcdef; c.zext.w a0)
#endif

        TEST_PASSFAIL

RVTEST_CODE_END

        .data
RVTEST_DATA_BEGIN

        TEST_DATA

load_data:  .byte 0x81, 0x7f, 0x02, 0xfe
        .align 3
store_data: .dword 0

RVTEST_DATA_END

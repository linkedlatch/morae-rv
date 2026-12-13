#ifndef MORAE_TRAP_TEST_H
#define MORAE_TRAP_TEST_H

#define TEST_TRAP(testnum, cause, tval, code...)                        \
        li TESTNUM, testnum;                                            \
        la s4, 2f;                                                      \
        code;                                                           \
        j fail;                                                         \
2:      li t0, cause;                                                   \
        bne s5, t0, fail;                                               \
        li t0, tval;                                                    \
        bne s6, t0, fail

#define TEST_TRAP_AT_PC(testnum, cause, code...)                        \
        li TESTNUM, testnum;                                            \
        la s4, 2f;                                                      \
1:      code;                                                           \
        j fail;                                                         \
2:      li t0, cause;                                                   \
        bne s5, t0, fail;                                               \
        la t0, 1b;                                                      \
        bne s6, t0, fail;                                               \
        bne s7, t0, fail

#define TEST_TRAP_AT_ADDR(testnum, cause, addr_reg, code...)           \
        li TESTNUM, testnum;                                            \
        la s4, 2f;                                                      \
        code;                                                           \
        j fail;                                                         \
2:      li t0, cause;                                                   \
        bne s5, t0, fail;                                               \
        bne s6, addr_reg, fail

#define TRAP_HANDLER                                                    \
        .align 2;                                                       \
        .global mtvec_handler;                                          \
mtvec_handler:                                                          \
        csrr s5, mcause;                                                \
        csrr s6, mtval;                                                 \
        csrr s7, mepc;                                                  \
        csrw mepc, s4;                                                  \
        mret

#endif

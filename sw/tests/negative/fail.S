#include "common.h"

    addi  x2, x0, 7
    sw    x2, 0(x30)
loop:
    jal   x0, loop

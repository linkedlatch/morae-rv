#include "common.h"

    lui   x3, 0x1
    ld    x2, 0(x3)
loop:
    jal   x0, loop

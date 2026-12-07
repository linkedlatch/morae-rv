#include "common.h"

    lui   x5, 0x1
    jalr  x0, 0(x5)
loop:
    jal   x0, loop

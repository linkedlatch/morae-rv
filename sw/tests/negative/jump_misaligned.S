#include "common.h"

    la    x5, loop
    .4byte 0x00001363 # bne x0, x0, .+6 (not taken)
    jalr  x0, 2(x5)
loop:
    jal   x0, loop

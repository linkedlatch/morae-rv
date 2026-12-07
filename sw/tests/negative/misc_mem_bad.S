#include "common.h"

    .word 0x0000300f
loop:
    jal   x0, loop

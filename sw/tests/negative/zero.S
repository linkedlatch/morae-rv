#include "common.h"

    .word 0x00000000
loop:
    jal   x0, loop

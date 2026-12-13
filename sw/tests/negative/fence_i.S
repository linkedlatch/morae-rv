#include "common.h"

    .word 0x0000100f
loop:
    jal   x0, loop

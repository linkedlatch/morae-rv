#include "common.h"

    .word 0x0200909b
loop:
    jal   x0, loop

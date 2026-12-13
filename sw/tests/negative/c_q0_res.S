#include "common.h"

    .2byte 0x9000
loop:
    jal   x0, loop

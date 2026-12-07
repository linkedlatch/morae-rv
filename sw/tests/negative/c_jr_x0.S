#include "common.h"

    .2byte 0x8002
loop:
    jal   x0, loop

#include "common.h"

    .2byte 0x8000
loop:
    jal   x0, loop

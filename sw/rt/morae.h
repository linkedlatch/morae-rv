#ifndef MORAE_H
#define MORAE_H

extern volatile char console;
extern volatile char roi;

static inline void morae_putc(char c) { console = c; }
static inline void roi_begin(void) { roi = 1; }
static inline void roi_end(void) { roi = 0; }

#endif

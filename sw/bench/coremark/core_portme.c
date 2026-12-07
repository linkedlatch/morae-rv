#include <stdarg.h>
#include "coremark.h"
#include "morae.h"

#if VALIDATION_RUN
volatile ee_s32 seed1_volatile = 0x3415;
volatile ee_s32 seed2_volatile = 0x3415;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PERFORMANCE_RUN
volatile ee_s32 seed1_volatile = 0x0;
volatile ee_s32 seed2_volatile = 0x0;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PROFILE_RUN
volatile ee_s32 seed1_volatile = 0x8;
volatile ee_s32 seed2_volatile = 0x8;
volatile ee_s32 seed3_volatile = 0x8;
#endif
volatile ee_s32 seed4_volatile = ITERATIONS;
volatile ee_s32 seed5_volatile = 0;

#define EE_TICKS_PER_SEC 1
#define DUMMY_TICKS      10

ee_u32 default_num_contexts = 1;

void start_time(void) { roi_begin(); }
void stop_time(void) { roi_end(); }
CORE_TICKS get_time(void) { return DUMMY_TICKS; }
secs_ret time_in_secs(CORE_TICKS ticks) { return ticks / EE_TICKS_PER_SEC; }

void portable_init(core_portable *p, int *argc, char *argv[])
{
  (void)argc;
  (void)argv;
  p->portable_id = 1;
}

void portable_fini(core_portable *p) { p->portable_id = 0; }

static void put_str(const char *s)
{
  while (*s) morae_putc(*s++);
}

static void put_num(unsigned long v, unsigned base, int width, char pad, int neg)
{
  char buf[24];
  int n = 0;
  do {
    buf[n++] = "0123456789abcdef"[v % base];
    v /= base;
  } while (v);
  if (neg) buf[n++] = '-';
  while (n < width) buf[n++] = pad;
  while (n) morae_putc(buf[--n]);
}

int ee_printf(const char *fmt, ...)
{
  va_list ap;
  va_start(ap, fmt);
  for (; *fmt; fmt++) {
    if (*fmt != '%') {
      morae_putc(*fmt);
      continue;
    }
    char pad = ' ';
    int width = 0, lng = 0;
    if (*++fmt == '0') pad = '0';
    while (*fmt >= '0' && *fmt <= '9') width = width * 10 + *fmt++ - '0';
    if (*fmt == 'l') lng = 1, fmt++;
    switch (*fmt) {
      case 'd': {
        long v = lng ? va_arg(ap, long) : va_arg(ap, int);
        put_num(v < 0 ? -v : v, 10, width, pad, v < 0);
        break;
      }
      case 'u': put_num(lng ? va_arg(ap, unsigned long) : va_arg(ap, unsigned), 10, width, pad, 0); break;
      case 'x': put_num(lng ? va_arg(ap, unsigned long) : va_arg(ap, unsigned), 16, width, pad, 0); break;
      case 's': put_str(va_arg(ap, const char *)); break;
      case 'c': morae_putc(va_arg(ap, int)); break;
      default: morae_putc(*fmt); break;
    }
  }
  va_end(ap);
  return 0;
}

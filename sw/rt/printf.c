#include <stdarg.h>
#include "morae.h"

int printf(const char *restrict fmt, ...);
int putchar(int c);
int puts(const char *s);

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

int printf(const char *restrict fmt, ...)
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

int putchar(int c)
{
  morae_putc(c);
  return c;
}

int puts(const char *s)
{
  put_str(s);
  morae_putc('\n');
  return 0;
}

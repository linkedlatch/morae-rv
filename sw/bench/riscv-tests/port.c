#include "encoding.h"
#include "morae.h"

void setStats(int enable)
{
  if (enable) roi_begin();
  else        roi_end();
}

long rvb_ticks(void)
{
  static long ticks;
  return ++ticks;
}

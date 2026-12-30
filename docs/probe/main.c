#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "probe.h"
int main(void) {
  static uint8_t out[256]; void *block = NULL;
  if (posix_memalign(&block, 16, 1 << 24)) return 1;
  printf("start %d\n", probe_start(block, 1 << 24, 4 << 20));
  const char *t[] = {"alpha+(beta+alpha)+gamma", "alpha+(beta", "a+a+a"};
  for (int i = 0; i < 3; i++) {
    int64_t names = 0, r = 0;
    int32_t s = probe_format((const uint8_t *)t[i], (int64_t)strlen(t[i]), out, 256, &names, &r);
    printf("status %d result %lld names %lld [%.*s]\n", s, (long long)r, (long long)names, r > 0 ? (int)r : 0, out);
  }
}

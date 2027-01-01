#include "call.h"

int main(void) {
  char *block = memory(4096);
  struct World *world = NULL;
  int64_t out[3] = {0, 0, 0}, n = -5;
  SHOW(quiet_divide(7, 2, &n));
  SHOW(quiet_start(NULL, 0, 1048576));
  SHOW(quiet_open(block, 4096, &world));
  // The pool is full at the fourth step.
  for (int64_t i = 0; i < 5; i++) {
    SHOW(quiet_step(world, i * i, out, 3, &n));
    printf("%lld %lld %lld %lld\n", (long long)n, (long long)out[0], (long long)out[1], (long long)out[2]);
  }
  SHOW(quiet_divide(7, 2, &n));
  printf("%lld\n", (long long)n);
  SHOW(quiet_divide(7, 0, &n));
  free(block);
  return 0;
}

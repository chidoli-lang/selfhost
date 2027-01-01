#include "call.h"

static struct Big big;

int main(void) {
  int64_t n = 0;
  double d = 0;
  SHOW(constants_sum(1, &n));
  // A start that is refused computes nothing.
  SHOW(constants_start(NULL, 0, 65536));
  SHOW(constants_sum(1, &n));
  for (int round = 0; round < 2; round++) {
    SHOW(constants_start(NULL, 0, 67108864));
    SHOW(constants_sum(1, &n));
    printf("%lld\n", (long long)n);
    SHOW(constants_sum(3, &n));
    SHOW(constants_copy(1, &big, &d));
    printf("%.17g %lld %d\n", d, (long long)big.x[149999], big.y[2].b[3999]);
  }
  return 0;
}

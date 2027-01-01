#define shapes_Point TwoPoint
#define shapes_Scene TwoScene
#include SECOND
#undef shapes_Point
#undef shapes_Scene
#include "call.h"

int main(void) {
  char *work = memory(64), *a = memory(4096), *b = memory(4096);
  struct shapes_Scene *one = NULL;
  struct TwoScene *two = NULL;
  struct shapes_Point point = {1.5, 7};
  int64_t n = -5;
  // Each has its own start.
  SHOW(one_start(work, 64, 1048576));
  SHOW(one_open(a, 4096, 2, &one));
  SHOW(two_open(b, 4096, 2, &two));
  SHOW(two_start(work, 64, 200000));
  SHOW(two_open(b, 4096, 2, &two));
  for (int i = 0; i < 2; i++) {
    SHOW(one_add(one, &point, -3, &n));
    printf("%lld\n", (long long)n);
    SHOW(two_add(two, (const struct TwoPoint *)&point, 300, &n));
    printf("%lld\n", (long long)n);
  }
  // A world of the other one is no world.
  SHOW(one_add((struct shapes_Scene *)two, &point, 1, &n));
  SHOW(two_add((struct TwoScene *)one, (const struct TwoPoint *)&point, 1, &n));
  SHOW(one_stop(one, true));
  SHOW(one_add(one, &point, 1, &n));
  SHOW(two_add(two, (const struct TwoPoint *)&point, 1, &n));
  SHOW(one_open(a, 4096, 2, &one));
  SHOW(one_stop(one, false));
  SHOW(one_down(1000, &n));
  printf("%lld\n", (long long)n);
  // A block that the second one takes from the first one.
  SHOW(one_open(a, 4096, 2, &one));
  SHOW(two_open(a, 4096, 2, &two));
  SHOW(one_add(one, &point, 1, &n));
  SHOW(two_add(two, (const struct TwoPoint *)&point, 1, &n));
  free(a);
  free(b);
  free(work);
  return 0;
}

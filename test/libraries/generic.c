#include "call.h"

int main(void) {
  char *block = memory(65536), *work = memory(65536);
  struct World *w = NULL;
  struct Vec3 middle = {1.5f, -2.5f, 3.0f}, to3 = {7, 7, 7};
  struct Vec2 at = {0.1f, 0.7f}, to = {9, 9};
  struct Vec4 color = {0.1f, 0.2f, 0.3f, 1e20f};
  struct Vec3 list[3] = {{1, 2, 3}, {0.1f, 0.3f, 0.7f}, {-1, 5, 1e-3f}};
  int64_t n = -5;
  float f = -5;

  SHOW(generic_start(work, 65536, 1048576));
  SHOW(generic_open(block, 65536, 2, NULL, &w));
  SHOW(generic_open(block, 65536, 2, &middle, &w));
  for (int i = 1; i <= 3; i++) {
    SHOW(generic_add(w, &at, &color, i * 3, &n));
    printf("%lld\n", (long long)n);
    SHOW(generic_sum(w, &to, &f));
    printf("%.9g %.9g %.9g\n", f, to.x, to.y);
  }
  for (int i = -1; i <= 3; i++) {
    SHOW(generic_pick(list, 3, i, &to3, &f));
    printf("%.9g %.9g %.9g %.9g\n", f, to3.x, to3.y, to3.z);
  }
  SHOW(generic_pick(list, 3, 1, &list[1], &f));
  free(block);
  free(work);
  return 0;
}

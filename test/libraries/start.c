#include "call.h"

static void *run(void *unused) {
  (void)unused;
  int64_t n = -5;
  // The numbers of 35.6, on a stack that is hardly larger.
  SHOW(demo_start(NULL, 0, 1048576));
  SHOW(demo_down(711, &n));
  printf("%lld\n", (long long)n);
  SHOW(demo_down(712, &n));
  printf("%lld\n", (long long)n);
  return NULL;
}

// However much stack there is, the frames have at most 64 MiB (11.3).
static void *run_deep(void *unused) {
  (void)unused;
  int64_t n = -5;
  SHOW(demo_start(NULL, 0, 536870912));
  int64_t low = 0, high = 1000000;
  while (high - low > 1) {
    int64_t middle = (low + high) / 2;
    if (demo_down(middle, &n) == 0) low = middle;
    else high = middle;
  }
  printf("the deepest call: %lld\n", (long long)low);
  return NULL;
}

int main(void) {
  char *work = memory(4096);
  int64_t n = -5;
  SHOW(demo_start(work, 64, 66915));
  SHOW(demo_down(0, &n));
  SHOW(demo_start(work, 64, INT64_MIN));
  SHOW(demo_start(work, 64, 0));
  SHOW(demo_start(work, -1, 1048576));
  SHOW(demo_start(work, 1073741825, 1048576));
  SHOW(demo_start(work + 8, -1, 0));
  SHOW(demo_start(work + 8, 64, 0));
  SHOW(demo_start(work + 1, 0, 1048576));
  SHOW(demo_start(NULL, 1, 1048576));
  SHOW(demo_start((void *)(UINTPTR_MAX - 15), 16, 1048576));
  SHOW(demo_start((void *)(UINTPTR_MAX - 15), 15, 0));
  SHOW(demo_down(0, &n));

  // An empty work block has room for arenas and pools with nothing in them.
  SHOW(demo_start(NULL, 0, 1048576));
  SHOW(demo_arena(0));
  SHOW(demo_arena(1));
  SHOW(demo_arenas(0, 0, &n));
  SHOW(demo_pools(3));
  // No sixteen bytes there: only an address is asked for.
  SHOW(demo_start((void *)(UINTPTR_MAX - 15), 15, 1048576));
  SHOW(demo_start(work, 0, 1048576));
  SHOW(demo_arena(0));
  SHOW(demo_arena(1));

  // The largest and the next one, also by rounding alone.
  for (int64_t size = 8; size < 10; size++) {
    SHOW(demo_start(work, size, 1048576));
    SHOW(demo_arena(size));
    SHOW(demo_arena(size + 1));
    SHOW(demo_arenas(1, 1, &n));
    printf("%lld\n", (long long)n);
    SHOW(demo_arenas(8, size - 8, &n));
    SHOW(demo_arenas(8, size - 7, &n));
  }
  SHOW(demo_arena(-1));
  SHOW(demo_arena(INT64_MAX));
  SHOW(demo_arena(INT64_MIN));
  SHOW(demo_arenas(9, INT64_MAX, &n));
  for (int i = 0; i < 9; i++) printf("%d ", work[i]);
  printf("\n");

  // The stack just for one call, and for some.
  SHOW(demo_start(work, 4096, 66915));
  SHOW(demo_start(work, 4096, 65536 + 4 * 2000));
  for (int64_t depth = 0; depth < 8; depth++) SHOW(demo_down(depth, &n));
  printf("%lld\n", (long long)n);
  SHOW(demo_start(work, 4096, INT64_MAX));
  SHOW(demo_start(work, 4096, 1048576));

  // Each stop twice, and something right after it.
  static const int codes[] = {101, 102, 103, 104, 201, 301, 401, 501, 502, 503, 504, 505, 506, 0};
  int64_t seen = 0;
  int32_t list[2] = {0, 0};
  for (int round = 0; round < 2; round++) {
    for (size_t i = 0; i < sizeof codes / sizeof codes[0]; i++) {
      SHOW(demo_stop(codes[i], &seen, list, 2, &n));
      printf("%lld %lld %d %d\n", (long long)n, (long long)seen, list[0], list[1]);
      SHOW(demo_arena(4096));
    }
  }
  SHOW(demo_stop(0, &seen, list, 0, &n));
  SHOW(demo_stop(0, &seen, NULL, 0, &n));

  void *block = memory(512);
  struct Cells *cells = NULL;
  SHOW(demo_open(block, 512, &cells));
  SHOW(demo_handle(cells));
  SHOW(demo_handle(cells));
  SHOW(demo_handle(cells));

  pthread_attr_t attributes;
  pthread_t thread;
  pthread_attr_init(&attributes);
  pthread_attr_setstacksize(&attributes, STACK);
  if (pthread_create(&thread, &attributes, run, NULL) != 0 || pthread_join(thread, NULL) != 0) return 9;
  pthread_attr_setstacksize(&attributes, 1073741824);
  if (pthread_create(&thread, &attributes, run_deep, NULL) != 0 || pthread_join(thread, NULL) != 0) return 9;
  free(block);
  free(work);
  return 0;
}

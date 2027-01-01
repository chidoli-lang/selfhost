#include "call.h"

// The size of a world with this many shots, and its place for a result that is not written.
#define ROOM(shots) (80 + 28 * (int64_t)(shots))

int main(void) {
  char *block = memory(65536), *other = memory(65536), *work = memory(1024);
  struct World *w = NULL, *v = NULL;
  struct Other *o = NULL;
  int64_t n = -5;
  float f = -5;
  bool b = false;

  // The table of 35.7.
  SHOW(game_open(block, 65536, 1, &w));
  SHOW(game_start(work, 1024, 1048576));
  SHOW(game_open(block, 65536, 1, &w));
  SHOW(game_open(other, 65536, 1, &v));
  printf("%d %d\n", (char *)w == block, (char *)v == other);
  SHOW(game_step(w, true, &n));
  printf("%lld\n", (long long)n);
  SHOW(game_step(NULL, true, &n));
  SHOW(game_step(w, true, (int64_t *)w));
  SHOW(game_step(w, true, &n));
  printf("%lld\n", (long long)n);
  SHOW(game_step(w, false, &n));
  SHOW(game_step(v, false, &n));
  printf("%lld\n", (long long)n);
  SHOW(game_open(block, 65536, -1, &w));
  SHOW(game_step(w, false, &n));
  SHOW(game_open(block, 65536, 1, &w));
  SHOW(game_step(w, false, &n));
  printf("%lld\n", (long long)n);

  // Blocks that are just long enough, and one byte too short.
  for (int shots = 0; shots < 65; shots += 16) {
    printf("%d shots\n", shots);
    SHOW(game_open(block, ROOM(shots), shots, &w));
    SHOW(game_step(w, shots > 0, &n));
    SHOW(game_open(block, ROOM(shots) - 1, shots, &w));
    SHOW(game_step(w, false, &n));
  }
  SHOW(game_open(block, 80, 0, &w));
  SHOW(game_open(block, 79, 0, &w));
  SHOW(game_open(block, 0, 0, &w));
  SHOW(game_open(block, -1, 0, &w));
  SHOW(game_open(block, INT64_MIN, 0, &w));
  SHOW(game_open(block, 1073741825, 0, &w));
  SHOW(game_open(NULL, 65536, 0, &w));
  SHOW(game_open(NULL, 0, 0, &w));
  SHOW(game_open(block + 8, 1000, 0, &w));
  SHOW(game_open((void *)(UINTPTR_MAX - 15), 80, 0, &w));
  SHOW(game_open(block, 65536, 0, NULL));
  SHOW(game_open(block, 65536, 0, (struct World **)(block + 4)));
  SHOW(game_open(block, 65536, 0, (struct World **)(block + 65528)));
  SHOW(game_open(block, 65528, 0, (struct World **)(block + 65528)));
  SHOW(game_open(work, 1024, 0, &w));

  // A refused opening leaves the world that is there.
  SHOW(game_open(block, 65536, 3, &w));
  SHOW(game_step(w, true, &n));
  SHOW(game_open(block, 65536, 3, NULL));
  SHOW(game_open(block, 79, 3, &w));
  SHOW(game_step(w, true, &n));
  printf("%lld\n", (long long)n);

  // Two worlds, the same one twice, and a stop with both.
  SHOW(game_open(other, 4096, 5, &v));
  SHOW(game_step(v, true, &n));
  SHOW(game_sum(w, v, 2, &f));
  printf("%.9g\n", (double)f);
  SHOW(game_sum(w, w, 2, &f));
  printf("%.9g\n", (double)f);
  SHOW(game_sum(w, v, 0, &f));
  printf("%.9g\n", (double)f);
  SHOW(game_frame(w, &n));
  SHOW(game_both(w, w, 0, &n));
  SHOW(game_both(w, v, 0, &n));
  printf("%lld\n", (long long)n);
  SHOW(game_first(w, w, 0, &b));
  printf("%d\n", b);
  SHOW(game_first(w, v, 0, &b));
  printf("%d\n", b);
  SHOW(game_both(w, v, 99, &n));
  SHOW(game_frame(w, &n));
  SHOW(game_frame(v, &n));

  // Another type in the same block, and a world that was moved or damaged.
  SHOW(game_open_other(7, block, 65536, (const uint8_t *)"abc", 3, 2, &o));
  SHOW(game_other(o, 5, &n));
  printf("%lld\n", (long long)n);
  SHOW(game_frame((struct World *)o, &n));
  SHOW(game_open_other(8, block, 65536, NULL, 0, 2, &o));
  SHOW(game_other(o, 5, &n));
  SHOW(game_other(o, 5, &n));
  SHOW(game_open_other(7, block, 65536, (const uint8_t *)"abcdefghi", 9, 2, &o));
  SHOW(game_open_other(7, block, 65536, (const uint8_t *)"\xff", 1, 2, &o));
  // No world is in the block now, so C may write there.
  block[65000] = 'a';
  SHOW(game_open_other(7, block, 65536, (const uint8_t *)block + 65000, 1, 2, &o));
  SHOW(game_open_other(7, block, 65000, (const uint8_t *)block + 65000, 1, 2, &o));
  SHOW(game_open(block, 400, 2, &w));
  memcpy(other, block, 400);
  SHOW(game_frame((struct World *)other, &n));
  SHOW(game_frame(w, &n));
  // The result may lie behind the block, but not in it.
  SHOW(game_frame(w, (int64_t *)(block + 400)));
  SHOW(game_frame(w, (int64_t *)(block + 392)));
  memset(other, 0, 64);
  SHOW(game_frame((struct World *)other, &n));
  SHOW(game_frame((struct World *)(block + 8), &n));
  SHOW(game_frame((struct World *)(UINTPTR_MAX - 15), &n));

  // Another start leaves the worlds open, and a refused one everything.
  char *more = memory(64);
  SHOW(game_start(more, 64, 1048576));
  SHOW(game_step(w, true, &n));
  printf("%lld\n", (long long)n);
  SHOW(game_start(more, 65, 100));
  SHOW(game_open_other(7, other, 65536, (const uint8_t *)"abc", 3, 2, &o));
  SHOW(game_start(more, 63, 1048576));
  SHOW(game_open_other(7, other, 65536, (const uint8_t *)"abc", 3, 2, &o));
  free(block);
  free(other);
  free(work);
  free(more);
  return 0;
}

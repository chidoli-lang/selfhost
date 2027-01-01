#include "call.h"

static int64_t n = -5;

static void crossed(const char *what, struct World *one, struct World *other) {
  printf("%s: ", what);
  SHOW(memory_crossed(one, other, &n));
  printf("%lld\n", (long long)n);
}

int main(void) {
  char *first = memory(4096), *second = memory(4096), *last = memory(4096), *work = memory(256);
  struct World *w = NULL, *v = NULL, *x = NULL;

  // No two pools have the same number, also with a start between them.
  SHOW(memory_start(work, 128, 1048576));
  SHOW(memory_open(first, 4096, 3, &w));
  SHOW(memory_add(w, 5, &n));
  SHOW(memory_start(work, 64, 1048576));
  SHOW(memory_open(second, 4096, 3, &v));
  SHOW(memory_add(v, 6, &n));
  crossed("the first with the second", w, v);
  crossed("the second with the first", v, w);
  crossed("the second with itself", v, v);

  // A start that is refused leaves the work block, for each reason.
  SHOW(memory_start(work, 256, 0));
  SHOW(memory_arena(64, &n));
  SHOW(memory_arena(65, &n));
  SHOW(memory_start(work + 8, 240, 1048576));
  SHOW(memory_arena(65, &n));
  SHOW(memory_start(NULL, 8, 1048576));
  SHOW(memory_arena(64, &n));
  SHOW(memory_start(work, -1, 1048576));
  SHOW(memory_arena(64, &n));

  // Counts whose product with the size of an element does not fit into 64 bits. 16 and 4 bytes are the sizes.
  struct Pair pairs[2] = {{1, 2, 3}, {3, 4, 5}};
  int32_t numbers[2] = {0};
  static const uint16_t table[2][3] = {{0}, {1, 2, 3}};
  const uint8_t *text = (const uint8_t *)"abc";
  static const int64_t counts[] = {INT64_C(1) << 60,       (INT64_C(1) << 60) + 1, (INT64_C(1) << 61) + 1,
                                   (INT64_C(1) << 62) + 1, INT64_MIN + 1,          INT64_MAX,
                                   268435457,              1073741825,             -1};
  for (size_t i = 0; i < sizeof counts / sizeof counts[0]; i++) {
    printf("%lld\n", (long long)counts[i]);
    SHOW(memory_take(pairs, counts[i], numbers, 2, &table, text, 3, &n));
    SHOW(memory_take(pairs, 2, numbers, counts[i], &table, text, 3, &n));
    // The bytes of a text with a length that is right are read.
    if (counts[i] != 268435457) SHOW(memory_take(pairs, 2, numbers, 2, &table, text, counts[i], &n));
  }

  // The ends of what UTF-8 allows (22.2).
  static const char *const texts[] = {"\xF0\x90\x80\x80", "\xF0\x8F\xBF\xBF", "\xF4\x8F\xBF\xBF", "\xF4\x90\x80\x80", "\xF5\x80\x80\x80",
                                      "\xF7\xBF\xBF\xBF", "\xF8\x88\x80\x80", "\xED\x9F\xBF",     "\xED\xA0\x80",     "\xEE\x80\x80",
                                      "\xE0\xA0\x80",     "\xE0\x9F\xBF",     "\xC2\x80",         "\xC1\xBF",         "\xDF\xBF",
                                      "\xC2",             "\x80",             "\x7F",             "\xE2\x82",         "a\xC2z"};
  for (size_t i = 0; i < sizeof texts / sizeof texts[0]; i++) {
    printf("text %d ", (int)i);
    SHOW(memory_take(pairs, 2, numbers, 2, &table, (const uint8_t *)texts[i], (int64_t)strlen(texts[i]), &n));
  }

  // Two things in the same place, where both are only read or one is empty, and where not.
  SHOW(memory_take(pairs, 2, (int32_t *)pairs, 0, &table, (const uint8_t *)table, 1, &n));
  SHOW(memory_take((struct Pair *)pairs, 0, numbers, 2, &table, (const uint8_t *)numbers, 2, &n));
  SHOW(memory_take(pairs, 2, numbers, 2, &table, (const uint8_t *)pairs + 31, 1, &n));
  SHOW(memory_take(pairs, 2, numbers, 2, &table, (const uint8_t *)pairs + 32, 0, &n));
  SHOW(memory_take(pairs, 2, NULL, 0, &table, NULL, 0, &n));
  SHOW(memory_take(pairs, 2, numbers, 2, &table, NULL, 1, NULL));
  printf("%lld %lld\n", (long long)n, (long long)pairs[0].a);

  // An opening that takes worlds too, and one that stops.
  SHOW(memory_third(last, 4096, w, v, 2, &x));
  crossed("the new one with itself", x, x);
  crossed("the second with the new one", v, x);
  SHOW(memory_third(last, 4096, x, v, 2, &x));
  SHOW(memory_third(last, 4096, w, w, 2, &x));
  SHOW(memory_third(last, 4096, w, v, 2, (struct World **)v));
  crossed("the new one with the first", x, w);
  SHOW(memory_third(last, 4096, w, v, 3, &x));
  crossed("the new one with itself", x, x);
  crossed("the first with itself", w, w);
  crossed("the second with itself", v, v);
  SHOW(memory_third(last, 4096, w, v, 2, &x));
  free(first);
  free(second);
  free(last);
  free(work);
  return 0;
}

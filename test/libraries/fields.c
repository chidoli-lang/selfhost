#include "call.h"

static int64_t n = -5;
static int64_t row = -5;
static double sum = -5;

static void fill(struct Names *w, int count) {
  for (int i = 0; i < count; i++) {
    SHOW(fields_add(w, (uint32_t)(i * 5 + 3), &n));
    printf("%lld\n", (long long)n);
  }
  SHOW(fields_find(w, 13, &row));
  printf("%lld\n", (long long)row);
  SHOW(fields_find(w, 14, &row));
  printf("%lld\n", (long long)row);
  SHOW(fields_words(w, &n));
  printf("%lld\n", (long long)n);
}

int main(void) {
  char *block = memory(4096), *second = memory(4096), *work = memory(256);
  struct Names *w = NULL;
  struct Mixed *m = NULL;
  SHOW(fields_start(work, 256, 1048576));

  // Each size of a block up to one that is long enough: the numbers of 38.7 are 79, 207 and 208.
  for (int64_t size = 0; size <= 216; size++) {
    printf("%lld ", (long long)size);
    SHOW(fields_open(block, size, 4, &w));
  }
  for (int64_t size = 0; size <= 224; size++) {
    printf("%lld ", (long long)size);
    SHOW(fields_mixed(block, size, 3, 4, &m));
  }
  SHOW(fields_open(block, 4096, -1, &w));
  SHOW(fields_open(block, 4096, 0, &w));
  fill(w, 1);
  SHOW(fields_open(block, 208, 4, &w));
  fill(w, 4);

  // Closed by the stop, and opened again in the same block: nothing is left of the first one.
  SHOW(fields_add(w, 1, &n));
  SHOW(fields_words(w, &n));
  SHOW(fields_open(block, 208, 4, &w));
  fill(w, 2);
  SHOW(fields_clear(w));
  fill(w, 4);

  SHOW(fields_mixed(second, 4096, 3, 2, &m));
  SHOW(fields_log(m, w, 2, 0.5, &sum));
  printf("%f\n", sum);
  SHOW(fields_log(m, w, 1, 1.5, &sum));
  printf("%f\n", sum);
  SHOW(fields_log(m, w, 0, 1.5, &sum));
  SHOW(fields_log(m, w, 0, 1.5, &sum));
  SHOW(fields_words(w, &n));
  SHOW(fields_mixed(second, 4096, 3, 2, &m));
  SHOW(fields_log(m, w, 2, 0.5, &sum));
  SHOW(fields_log(m, w, 2, 0.5, &sum));
  SHOW(fields_mixed(second, 4096, 3, 2, &m));
  SHOW(fields_log(m, w, 3, 0.5, &sum));
  printf("%f\n", sum);
  free(block);
  free(second);
  free(work);
  return 0;
}

/* lex <file>: writes the tokens and comments of a Chidoli file (docs/tokens.md).
   Files and memory are here, everything else is in lex_main.chi. */
#include <stdio.h>
#include <stdlib.h>

#include "lex.h"

/* One byte more than a source may have: enough to see that it is too large. */
#define MOST ((size_t)4 * 1024 * 1024 + 1)
#define STACK ((int64_t)1 << 20)

static int fail(const char *what, int32_t status) {
  fprintf(stderr, "lex: %s failed with %d\n", what, (int)status);
  return 3;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: lex <file>\n");
    return 2;
  }
  uint8_t *source = malloc(MOST);
  FILE *file = fopen(argv[1], "rb");
  if (source == NULL || file == NULL) {
    perror(argv[1]);
    return 2;
  }
  size_t length = fread(source, 1, MOST, file);
  if (ferror(file)) {
    perror(argv[1]);
    return 2;
  }
  fclose(file);

  /* The first start has no memory: it is only for the two sizes. */
  int64_t work_bytes = 0, text_bytes = 0;
  int32_t status = lex_start(NULL, 0, STACK);
  if (status != 0) return fail("lex_start", status);
  status = lex_work_bytes((int64_t)length, &work_bytes);
  if (status != 0) return fail("lex_work_bytes", status);
  status = lex_text_bytes((int64_t)length, &text_bytes);
  if (status != 0) return fail("lex_text_bytes", status);

  void *work = malloc((size_t)work_bytes);
  uint8_t *text = malloc((size_t)text_bytes);
  if (work == NULL || text == NULL) {
    fprintf(stderr, "lex: no memory\n");
    return 3;
  }
  status = lex_start(work, work_bytes, STACK);
  if (status != 0) return fail("lex_start", status);

  int32_t failed = 0;
  int64_t used = 0;
  status = lex_run(source, (int64_t)length, text, text_bytes, &failed, &used);
  if (status != 0) return fail("lex_run", status);
  if (fwrite(text, 1, (size_t)used, stdout) != (size_t)used || fflush(stdout) != 0) {
    perror("lex: standard output");
    return 3;
  }
  free(text);
  free(work);
  free(source);
  return failed ? 1 : 0;
}

/* parse [--parens] <file>: writes the tree of a Chidoli file (docs/tree.md).
   Files, memory and the stack are here, everything else is in parse_main.chi. */
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "parse.h"

/* One byte more than a source may have: enough to see that it is too large. */
#define MOST ((size_t)4 * 1024 * 1024 + 1)
/* The library may use a quarter of the stack (35.6). The parser calls itself only
   for a bracket and for an operator of a higher precedence, so it is deepest with
   256 brackets and all ten precedences before each. That file, a call in a call,
   needs between 20 and 21 MiB, measured with other values of STACK. */
#ifndef STACK
#define STACK ((int64_t)32 << 20)
#endif

static const char *path;
static bool parens;

static int fail(const char *what, int32_t status) {
  fprintf(stderr, "parse: %s failed with %d\n", what, (int)status);
  return 3;
}

/* Writes what the library has written. It lends no bytes, so they are copied, a part at a time. */
static int print(const struct output_Text *text) {
  static uint8_t part[1 << 16];
  for (int64_t start = 0, count = 1; count > 0; start += count) {
    int32_t status = parse_take(text, start, part, sizeof part, &count);
    if (status != 0) return fail("parse_take", status);
    if (fwrite(part, 1, (size_t)count, stdout) != (size_t)count) count = -1;
    if (count < 0 || (count == 0 && fflush(stdout) != 0)) {
      perror("parse: standard output");
      return 3;
    }
  }
  return 0;
}

static int run(void) {
  uint8_t *source = malloc(MOST);
  FILE *file = fopen(path, "rb");
  if (source == NULL || file == NULL) {
    perror(path);
    return 2;
  }
  size_t length = fread(source, 1, MOST, file);
  if (ferror(file)) {
    perror(path);
    return 2;
  }
  fclose(file);

  /* The first start has no memory: it is only for the two sizes. */
  int64_t work_bytes = 0, text_bytes = 0;
  int32_t status = parse_start(NULL, 0, STACK);
  if (status != 0) return fail("parse_start", status);
  status = parse_work_bytes((int64_t)length, &work_bytes);
  if (status != 0) return fail("parse_work_bytes", status);
  status = parse_text_bytes((int64_t)length, &text_bytes);
  if (status != 0) return fail("parse_text_bytes", status);

  void *work = malloc((size_t)work_bytes);
  void *block = malloc((size_t)text_bytes);
  if (work == NULL || block == NULL) {
    fprintf(stderr, "parse: no memory\n");
    return 3;
  }
  status = parse_start(work, work_bytes, STACK);
  if (status != 0) return fail("parse_start", status);

  struct output_Text *text = NULL;
  status = parse_open(block, text_bytes, text_bytes, &text);
  if (status != 0) return fail("parse_open", status);

  int32_t failed = 0;
  status = parse_run(source, (int64_t)length, parens, text, &failed);
  if (status != 0) return fail("parse_run", status);
  if (print(text) != 0) return 3;
  free(block);
  free(work);
  free(source);
  return failed ? 1 : 0;
}

static void *run_thread(void *result) {
  *(int *)result = run();
  return NULL;
}

int main(int argc, char **argv) {
  parens = argc == 3 && strcmp(argv[1], "--parens") == 0;
  if (argc != 2 && !parens) {
    fprintf(stderr, "usage: parse [--parens] <file>\n");
    return 2;
  }
  path = argv[argc - 1];

  /* A thread, because its stack can be chosen: the one of `main` may be smaller. */
  int result = 3;
  pthread_attr_t attributes;
  pthread_t thread;
  int error = pthread_attr_init(&attributes);
  if (error == 0) error = pthread_attr_setstacksize(&attributes, (size_t)STACK + (1 << 20));
  if (error == 0) error = pthread_create(&thread, &attributes, run_thread, &result);
  if (error == 0) error = pthread_join(thread, NULL);
  if (error != 0) {
    fprintf(stderr, "parse: thread: %s\n", strerror(error));
    return 3;
  }
  return result;
}

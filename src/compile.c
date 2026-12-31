/* compile <file>: writes the C of a Chidoli program, or why there is none
   (docs/compiler.md). Files, memory and the stack are here, everything else is in
   compile_main.chi. */
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "compile.h"

/* One byte more than a source may have: enough to see that it is too large. */
#define MOST ((size_t)4 * 1024 * 1024 + 1)
/* The library may use a quarter of the stack (35.6). The parser needs the most, as in
   parse.c. The later passes call themselves only for a block. */
#ifndef STACK
#define STACK ((int64_t)32 << 20)
#endif

/* Not an answer about the program: the compiler itself has failed. */
#define FAILED 4

static const char *path;

static int fail(const char *what, int32_t status) {
  fprintf(stderr, "compile: %s failed with %d\n", what, (int)status);
  return FAILED;
}

static int run(void) {
  uint8_t *source = malloc(MOST);
  if (source == NULL) return fail("malloc", 0);
  FILE *file = fopen(path, "rb");
  if (file == NULL) {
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
  int64_t work_bytes = 0, text_bytes = 0, path_length = (int64_t)strlen(path);
  int32_t status = compile_start(NULL, 0, STACK);
  if (status != 0) return fail("compile_start", status);
  status = compile_work_bytes((int64_t)length, &work_bytes);
  if (status != 0) return fail("compile_work_bytes", status);
  status = compile_text_bytes((int64_t)length, path_length, &text_bytes);
  if (status != 0) return fail("compile_text_bytes", status);

  void *work = malloc((size_t)work_bytes);
  uint8_t *text = malloc((size_t)text_bytes);
  if (work == NULL || text == NULL) return fail("malloc", 0);
  status = compile_start(work, work_bytes, STACK);
  if (status != 0) return fail("compile_start", status);

  int32_t result = 0;
  int64_t used = 0;
  status = compile_run(source, (int64_t)length, (const uint8_t *)path, path_length, text, text_bytes, &result, &used);
  if (status != 0) return fail("compile_run", status);
  if (fwrite(text, 1, (size_t)used, stdout) != (size_t)used || fflush(stdout) != 0) {
    perror("compile: standard output");
    return FAILED;
  }
  free(text);
  free(work);
  free(source);
  return result;
}

static void *run_thread(void *result) {
  *(int *)result = run();
  return NULL;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: compile <file>\n");
    return 2;
  }
  path = argv[1];
  /* It could not stand in an error line (12.3, 13.1). */
  for (const char *c = path; *c != 0; c++) {
    if ((unsigned char)*c < 0x20) {
      fprintf(stderr, "compile: a byte below 0x20 in the path\n");
      return 2;
    }
  }

  /* A thread, because its stack can be chosen: the one of `main` may be smaller. */
  int result = FAILED;
  pthread_attr_t attributes;
  pthread_t thread;
  int error = pthread_attr_init(&attributes);
  if (error == 0) error = pthread_attr_setstacksize(&attributes, (size_t)STACK + (1 << 20));
  if (error == 0) error = pthread_create(&thread, &attributes, run_thread, &result);
  if (error == 0) error = pthread_join(thread, NULL);
  if (error != 0) {
    fprintf(stderr, "compile: thread: %s\n", strerror(error));
    return FAILED;
  }
  return result;
}

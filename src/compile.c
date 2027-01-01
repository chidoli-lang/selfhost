/* compile [--library | --check | --header] <file>: writes the C of a Chidoli program or library, only its
   errors, or the header of a library, or why there is none (docs/compiler.md). Files, memory and the stack are here, everything else is in
   compile_main.chi. */
#include <dirent.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#include "compile.h"

/* All files of a program together, and one byte more: enough to see that they are too large. */
#define MOST ((size_t)4 * 1024 * 1024 + 1)
/* 12.6. */
#define MODULES 1024
/* The library may use a quarter of the stack (35.6). The parser needs the most, as in
   parse.c. The later passes call themselves only for a block. */
#ifndef STACK
#define STACK ((int64_t)32 << 20)
#endif

/* Not an answer about the program: the compiler itself has failed. */
#define FAILED 4

/* The lines about one file: its error, or none. */
#define LINE 1024

static const char *path;

/* What to write: a row of `options`, which is the number in program.chi. */
static int32_t purpose;
static const char *const options[] = {"", "--library", "--check", "--header"};

static int fail(const char *what, int32_t status) {
  fprintf(stderr, "compile: %s failed with %d\n", what, (int)status);
  return FAILED;
}

/* The text of all files so far, one after the other. */
static uint8_t *text;
static size_t length;

/* The memory of the library. It is made anew when a larger one is needed. */
static void *work;
static int64_t work_size;

static int32_t start(int64_t size) {
  if (size > work_size) {
    free(work);
    work = malloc((size_t)size);
    work_size = work == NULL ? 0 : size;
  }
  return compile_start(work, work_size, STACK);
}

/* Adds a file to the text. Gives 0, or 2 for one that cannot be read. */
static int read_file(const char *name) {
  /* Only a file is read (12.3): the opening of a pipe would wait for someone who writes. */
  struct stat status;
  if (stat(name, &status) == 0 && !S_ISREG(status.st_mode)) {
    fprintf(stderr, "compile: %s is not a file\n", name);
    return 2;
  }
  FILE *file = fopen(name, "rb");
  if (file == NULL) {
    perror(name);
    return 2;
  }
  length += fread(text + length, 1, MOST - length, file);
  int bad = ferror(file);
  if (bad) perror(name);
  fclose(file);
  return bad ? 2 : 0;
}

/* Whether the directory has an entry with exactly this name (23.2): opening the file would not tell, where the
   file system does not see the difference between `a` and `A`. Gives 1 or 0, or -1 for a directory that cannot
   be read. */
static int has_entry(const char *directory, const char *name) {
  DIR *open = opendir(directory);
  if (open == NULL) return -1;
  int found = 0;
  struct dirent *entry;
  errno = 0;
  while (!found && (entry = readdir(open)) != NULL) found = strcmp(entry->d_name, name) == 0;
  if (!found && errno != 0) found = -1;
  closedir(open);
  return found;
}

/* Reads the file of an imported module, if there is one. */
static int read_module(struct modules_Module *part) {
  const char *slash = strrchr(path, '/');
  size_t directory = slash == NULL ? 0 : (size_t)(slash - path) + 1;
  size_t name_length = (size_t)part->name_length;
  char *name = malloc(directory + name_length + 5);
  if (name == NULL) return fail("malloc", 0);
  memcpy(name, path, directory);
  name[directory] = 0;
  char entry[260];
  memcpy(entry, text + part->name, name_length);
  memcpy(entry + name_length, ".chi", 5);
  int found = has_entry(directory == 0 ? "." : name, entry);
  int result = 0;
  if (found < 0) {
    perror(directory == 0 ? "." : name);
    result = 2;
  } else if (found) {
    memcpy(name + directory, entry, name_length + 5);
    result = read_file(name);
  }
  part->length = found > 0 ? (int64_t)length - part->start : -1;
  free(name);
  return result;
}

/* Writes what the library has written. */
static int print(const uint8_t *bytes, int64_t size) {
  if (fwrite(bytes, 1, (size_t)size, stdout) == (size_t)size && fflush(stdout) == 0) return 0;
  perror("compile: standard output");
  return FAILED;
}

/* Reads the program: each file is checked before the next one is read (23.3). */
static int read_program(struct modules_Module *parts, int64_t *count) {
  *count = 1;
  for (int64_t i = 0; i < *count; i++) {
    parts[i].start = (int64_t)length;
    int result = i == 0 ? read_file(path) : read_module(&parts[i]);
    if (result != 0) return result;
    if (i == 0) parts[i].length = (int64_t)length;
    if (parts[i].length < 0) continue;

    int64_t size = 0, used = 0;
    int32_t status = compile_next_bytes(parts[i].length, &size);
    if (status != 0) return fail("compile_next_bytes", status);
    status = start(size);
    if (status != 0) return fail("compile_start", status);
    uint8_t line[LINE];
    status = compile_next(text, (int64_t)length, (const uint8_t *)path, (int64_t)strlen(path), parts, MODULES, i,
                          count, line, sizeof line, &used);
    if (status != 0) return fail("compile_next", status);
    if (used > 0) {
      result = print(line, used);
      return result == 0 ? 1 : result;
    }
  }
  return 0;
}

static int run(void) {
  static struct modules_Module parts[MODULES];
  text = malloc(MOST);
  if (text == NULL) return fail("malloc", 0);
  /* The first start has no memory: it is only for the sizes. */
  int32_t status = start(0);
  if (status != 0) return fail("compile_start", status);
  int64_t count = 0;
  int answer = read_program(parts, &count);
  if (answer != 0) return answer;

  int64_t work_bytes = 0, out_bytes = 0, path_length = (int64_t)strlen(path);
  status = compile_work_bytes((int64_t)length, &work_bytes);
  if (status != 0) return fail("compile_work_bytes", status);
  status = compile_text_bytes((int64_t)length, path_length, count, purpose, &out_bytes);
  if (status != 0) return fail("compile_text_bytes", status);
  uint8_t *out = malloc((size_t)out_bytes);
  if (out == NULL) return fail("malloc", 0);
  status = start(work_bytes);
  if (status != 0) return fail("compile_start", status);

  int32_t result = 0;
  int64_t used = 0;
  status = compile_run(text, (int64_t)length, (const uint8_t *)path, path_length, parts, count, purpose, out, out_bytes, &result,
                       &used);
  if (status != 0) return fail("compile_run", status);
  int printed = print(out, used);
  free(out);
  free(work);
  free(text);
  return printed != 0 ? printed : result;
}

static void *run_thread(void *result) {
  *(int *)result = run();
  return NULL;
}

int main(int argc, char **argv) {
  for (int32_t i = 1; argc == 3 && i < 4; i++) {
    if (strcmp(argv[1], options[i]) == 0) purpose = i;
  }
  if (argc != (purpose == 0 ? 2 : 3)) {
    fprintf(stderr, "usage: compile [--library | --check | --header] <file>\n");
    return 2;
  }
  path = argv[argc - 1];
  /* It could not stand in an error line (12.3, 13.1). */
  for (const char *c = path; *c != 0; c++) {
    if ((unsigned char)*c < 0x20) {
      fprintf(stderr, "compile: a byte below 0x20 in the path\n");
      return 2;
    }
  }

  /* 12.2. */
  const char *slash = strrchr(path, '/');
  size_t name_length = strlen(slash == NULL ? path : slash + 1);
  if (name_length < 5 || strcmp(path + strlen(path) - 4, ".chi") != 0) {
    fprintf(stderr, "compile: the name of the file does not end with .chi\n");
    return 2;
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

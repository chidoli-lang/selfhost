/* compile [--library | --check | --header] <file>: writes the C of a Chidoli program or library, only its
   errors, or the header of a library, or why there is none (docs/compiler.md). Files, memory and the stack are here, everything else is in
   compile_main.chi. */
/* For `strdup`. */
#define _POSIX_C_SOURCE 200809L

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

static const char *path;

/* What to write: a row of `options`, which is the number in program.chi. */
static int32_t purpose;
static const char *const options[] = {"", "--library", "--check", "--header"};
/* The same for a program with a file that cannot be read. It has no option. */
#define ONLY_READING 4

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

/* The file or directory that cannot be read, and the number of the error, or 0 for what is not a file. An error in a
   file before it goes first (23.3), so nothing is printed before the program was read. */
static char *unreadable;
static int unreadable_error;

static int note_unreadable(const char *name, int error) {
  size_t bytes = strlen(name) + 1;
  unreadable = malloc(bytes);
  if (unreadable == NULL) return fail("malloc", 0);
  memcpy(unreadable, name, bytes);
  unreadable_error = error;
  return 2;
}

static int print_unreadable(void) {
  if (unreadable_error == 0) {
    fprintf(stderr, "compile: %s is not a file\n", unreadable);
  } else {
    fprintf(stderr, "%s: %s\n", unreadable, strerror(unreadable_error));
  }
  return 2;
}

/* Adds a file to the text. Gives 0, or 2 for one that cannot be read. */
static int read_file(const char *name) {
  /* Only a file is read (12.3): the opening of a pipe would wait for someone who writes. */
  struct stat status;
  if (stat(name, &status) == 0 && !S_ISREG(status.st_mode)) return note_unreadable(name, 0);
  FILE *file = fopen(name, "rb");
  if (file == NULL) return note_unreadable(name, errno);
  length += fread(text + length, 1, MOST - length, file);
  int result = ferror(file) ? note_unreadable(name, errno) : 0;
  fclose(file);
  return result;
}

/* The names in the directory of the program, sorted. */
static char **entries;
static size_t entry_count;

static int by_name(const void *one, const void *other) {
  return strcmp(*(char *const *)one, *(char *const *)other);
}

/* Reads the directory. Gives 0, or -1 with `errno`, also for an error after some of the entries: `scandir` does not
   promise that, and a module that was not seen would be reported as missing. */
static int read_directory(const char *directory) {
  DIR *open = opendir(directory);
  if (open == NULL) return -1;
  size_t room = 0;
  struct dirent *entry;
  while (errno = 0, (entry = readdir(open)) != NULL) {
    if (entry_count == room) {
      room = room == 0 ? 64 : room * 2;
      char **more = realloc(entries, room * sizeof *more);
      if (more == NULL) break;
      entries = more;
    }
    entries[entry_count] = strdup(entry->d_name);
    if (entries[entry_count] == NULL) break;
    ++entry_count;
  }
  int error = errno;
  closedir(open);
  errno = error;
  if (error != 0) return -1;
  if (entry_count > 0) qsort(entries, entry_count, sizeof *entries, by_name);
  return 0;
}

/* Whether the directory of the program has an entry with exactly this name (23.2): opening the file would not tell,
   where the file system does not see the difference between `a` and `A`. The directory is read once, since each module
   asks. Gives 1 or 0, or -1 for a directory that cannot be read, which ends the program. */
static int has_entry(const char *directory, const char *name) {
  static int is_read;
  if (!is_read && read_directory(directory) != 0) return -1;
  is_read = 1;
  return entry_count > 0 && bsearch(&name, entries, entry_count, sizeof *entries, by_name) != NULL;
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
    result = note_unreadable(directory == 0 ? "." : name, errno);
  } else if (found) {
    memcpy(name + directory, entry, name_length + 5);
    result = read_file(name);
  }
  part->length = found > 0 ? (int64_t)length - part->start : -1;
  free(name);
  return result;
}

/* Writes what the library has written. It lends no bytes, so they are copied, a part at a time. */
static int print(const struct output_Text *text) {
  static uint8_t part[1 << 16];
  for (int64_t start = 0, count = 1; count > 0; start += count) {
    int32_t status = compile_take(text, start, part, sizeof part, &count);
    if (status != 0) return fail("compile_take", status);
    if (fwrite(part, 1, (size_t)count, stdout) != (size_t)count) count = -1;
    if (count < 0 || (count == 0 && fflush(stdout) != 0)) {
      perror("compile: standard output");
      return FAILED;
    }
  }
  return 0;
}

/* Brings the files of the program into the text. Of each one only the head is read, for what it imports. It ends
   early at one that cannot be read, which is not in the count. */
static int read_program(struct modules_Module *parts, int64_t *count) {
  int64_t known = 1;
  for (*count = 0; *count < known; ++*count) {
    int64_t i = *count;
    parts[i].start = (int64_t)length;
    int result = i == 0 ? read_file(path) : read_module(&parts[i]);
    if (result != 0) return result;
    if (i == 0) parts[i].length = (int64_t)length;
    if (parts[i].length < 0) continue;
    int64_t head = 0, size = 0;
    int32_t status = compile_head_length(text, (int64_t)length, parts[i].start, &head);
    if (status != 0) return fail("compile_head_length", status);
    status = compile_next_bytes(head, &size);
    if (status != 0) return fail("compile_next_bytes", status);
    status = start(size);
    if (status != 0) return fail("compile_start", status);
    status = compile_next(text, (int64_t)length, (const uint8_t *)path, (int64_t)strlen(path), parts, MODULES, i, head,
                          &known);
    if (status != 0) return fail("compile_next", status);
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
  if (answer == 2) {
    if (count == 0) return print_unreadable();
    purpose = ONLY_READING;
  } else if (answer != 0) {
    return answer;
  }

  int64_t work_bytes = 0, out_bytes = 0, path_length = (int64_t)strlen(path);
  struct program_Room room = {0};
  status = compile_room(text, (int64_t)length, &room);
  if (status != 0) return fail("compile_room", status);
  status = compile_work_bytes(text, (int64_t)length, &room, &work_bytes);
  if (status != 0) return fail("compile_work_bytes", status);
  status = compile_text_bytes(text, (int64_t)length, &room, path_length, count, purpose, &out_bytes);
  if (status != 0) return fail("compile_text_bytes", status);
  void *block = malloc((size_t)out_bytes);
  if (block == NULL) return fail("malloc", 0);
  status = start(work_bytes);
  if (status != 0) return fail("compile_start", status);

  struct output_Text *out = NULL;
  status = compile_open(block, out_bytes, out_bytes, &out);
  if (status != 0) return fail("compile_open", status);

  int32_t result = 0;
  status = compile_run(text, (int64_t)length, &room, (const uint8_t *)path, path_length, parts, count, purpose, out,
                       &result);
  if (status != 0) return fail("compile_run", status);
  int printed = print(out);
  free(block);
  free(work);
  free(text);
  if (printed == 0 && result == 0 && purpose == ONLY_READING) return print_unreadable();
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

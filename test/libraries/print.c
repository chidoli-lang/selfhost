#include "call.h"
#include <fcntl.h>
#include <locale.h>
#include <signal.h>

static int pipe_ends[2];

// Fills the pipe, which nobody reads yet, so that the call waits.
static void *fill(void *unused) {
  (void)unused;
  return (void *)(intptr_t)print_many(50000);
}

static void *call(void *unused) {
  (void)unused;
  return (void *)(intptr_t)print_many(0);
}

static int on_thread(void *(*function)(void *)) {
  pthread_t thread;
  void *result = NULL;
  if (pthread_create(&thread, NULL, function, NULL) != 0 || pthread_join(thread, &result) != 0) exit(9);
  return (int)(intptr_t)result;
}

int main(void) {
  // If a call is refused that should write, nobody writes into the pipe below.
  alarm(60);
  void *block = memory(4096);
  struct Log *log = NULL;
  int64_t n = -5;
  signal(SIGPIPE, SIG_IGN);
  SHOW(print_many(3));
  printf("before a start, on a thread: %d\n", on_thread(call));
  SHOW(print_start(NULL, 0, 1048576));
  SHOW(print_open_loud(block, 4096, &log));
  for (int i = 0; i < 2; i++) {
    printf("locale %s\n", i == 0 ? "C" : setlocale(LC_ALL, "de_DE.UTF-8") == NULL ? "none" : "de");
    SHOW(print_all(log, 0.1f, -1.5e300, (const uint8_t *)"\xc3\xa9", 2, &n));
    SHOW(print_all(log, 3, -0.0, NULL, 0, &n));
    SHOW(print_all(log, 1e10f, 1e17, (const uint8_t *)"a\0b", 3, &n));
    SHOW(print_all(log, 1.0f / 0.0f, 0.0 / 0.0, (const uint8_t *)"", 0, &n));
    SHOW(print_all(log, -1.0f / 0.0f, 5e-324, (const uint8_t *)"\n", 1, &n));
    SHOW(print_all(log, 1e-5f, 123456.789, (const uint8_t *)"%s %n", 5, &n));
  }
  setlocale(LC_ALL, "C");
  printf("%lld\n", (long long)n);

  // Output that fails: the call ends, without a line, and the world is closed.
  fflush(stdout);
  int saved = dup(1);
  int closed = open("/dev/null", O_RDONLY);
  dup2(closed, 1);
  int failed = print_all(log, 1, 2, (const uint8_t *)"a", 1, &n);
  int after = print_all(log, 1, 2, (const uint8_t *)"a", 1, &n);
  int stop = print_then_stop((const uint8_t *)"a", 1);
  struct Log *none = NULL;
  int opening = print_open_loud(block, 4096, &none);
  dup2(saved, 1);
  printf("%d %d %d %d %lld %d\n", failed, after, stop, opening, (long long)n, none == NULL);
  SHOW(print_then_stop((const uint8_t *)"a", 1));
  SHOW(print_open(block, 4096, &log));
  SHOW(print_all(log, 1, 2, (const uint8_t *)"a", 1, &n));
  printf("%lld\n", (long long)n);

  // A line of a stop that cannot be written changes nothing.
  fflush(stderr);
  int errors = dup(2);
  dup2(closed, 2);
  stop = print_then_stop((const uint8_t *)"a", 1);
  dup2(errors, 2);
  printf("%d\n", stop);

  // While one call runs, all others are refused.
  if (pipe(pipe_ends) != 0) return 9;
  fflush(stdout);
  dup2(pipe_ends[1], 1);
  close(pipe_ends[1]);
  pthread_t thread;
  if (pthread_create(&thread, NULL, fill, NULL) != 0) return 9;
  char byte;
  // Its first byte is there, and the pipe is smaller than all it writes.
  if (read(pipe_ends[0], &byte, 1) != 1) return 9;
  int second = print_many(0);
  int start = print_start(NULL, 0, 1048576);
  int third = on_thread(call);
  int world = print_all(NULL, 1, 2, NULL, 5, NULL);
  long total = 1;
  while (total < 288890 && read(pipe_ends[0], &byte, 1) == 1) total++;
  void *result = NULL;
  pthread_join(thread, &result);
  dup2(saved, 1);
  printf("%d %d %d %d, %ld bytes, %d\n", second, start, third, world, total, (int)(intptr_t)result);
  SHOW(print_many(2));
  printf("on a thread: %d\n", on_thread(call));
  free(block);
  return 0;
}

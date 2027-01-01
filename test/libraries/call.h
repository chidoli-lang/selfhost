// For the C programs that call a library in two versions: everything they print must be the same (test/library.sh).
#include HEADER
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// A call and the number it gives. A stop writes its line to standard error, so nothing waits in a buffer.
#define SHOW(call) (printf("%s", #call), fflush(stdout), printf(" = %d\n", (int)(call)), fflush(stdout))

// Memory as `malloc` gives it, with a byte that is no 0.
static inline void *memory(size_t size) {
  void *p = malloc(size);
  if (p == NULL) exit(9);
  memset(p, 0xAB, size);
  return p;
}

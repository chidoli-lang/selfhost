#include "call.h"

int main(void) {
  int64_t n = -5;
  for (int64_t stack = 66910; stack < 66920; stack++) {
    printf("%lld ", (long long)stack);
    SHOW(stack_start(NULL, 0, stack));
  }
  // A budget that is used up exactly is enough: 345 bytes for each call, and four of the stack for each of them.
  for (int calls = 1; calls < 6; calls++) {
    for (int64_t more = -1; more < 2; more++) {
      if (stack_start(NULL, 0, 65536 + 1380 * calls + more) != 0) continue;
      printf("%d %lld ", calls, (long long)more);
      SHOW(stack_down(calls - 1, &n));
      printf("%lld ", (long long)n);
      SHOW(stack_down(calls, &n));
    }
  }
  SHOW(stack_start(NULL, 0, 1048576));
  SHOW(stack_down(711, &n));
  SHOW(stack_down(712, &n));
  // A start that is refused leaves the budget as it was.
  SHOW(stack_start(NULL, 0, 1000));
  SHOW(stack_down(711, &n));
  SHOW(stack_down(712, &n));
  return 0;
}

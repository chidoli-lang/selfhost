// This file comes before the C of the program, so it has to ask for the same functions of the system: Linux needs that.
#define _GNU_SOURCE
#define _DARWIN_C_SOURCE
/* For test/writes.sh: is included before the C of a program. Every `write` and `writev` to standard output
   is reported with its size on standard error. With CHD_PART each writes at most that many bytes, and every
   third one fails with EINTR first. */
#include <errno.h>
#include <stdio.h>
#include <sys/uio.h>
#include <unistd.h>

static ssize_t test_writev(int file, const struct iovec *parts, int count) {
    static int calls;
    size_t all = 0;
    for (int i = 0; i < count; i++) all += parts[i].iov_len;
    if (file == 1) dprintf(2, "%zu\n", all);
#ifdef CHD_PART
    if (++calls % 3 == 0) {
        errno = EINTR;
        return -1;
    }
    for (int i = 0; i < count; i++) {
        if (parts[i].iov_len > 0) {
            return write(file, parts[i].iov_base, parts[i].iov_len < CHD_PART ? parts[i].iov_len : CHD_PART);
        }
    }
    return 0;
#else
    (void)calls;
    return writev(file, parts, count);
#endif
}

static ssize_t test_write(int file, const void *text, size_t length) {
    struct iovec part = {(void *)text, length};
    return test_writev(file, &part, 1);
}

#define write test_write
#define writev test_writev

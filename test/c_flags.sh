#!/bin/sh
# c_flags.sh <cc>: the flags of 14.9 for the generated C, for this compiler and the machine it
# compiles for. `-lm` comes after the file, so it is not here. The stack is chosen by the program
# itself, so the linker needs no size for it.
flags="-std=c11 -O2 -fwrapv -fno-strict-aliasing -ffp-contract=off
-fno-optimize-sibling-calls -fno-finite-loops -fstack-usage -pthread"
# shellcheck disable=SC2086
macros=$($1 -dM -E -x c /dev/null) || exit 1
has() {
    case $macros in *"#define $1 "*) return 0 ;; esac
    return 1
}
if has __x86_64__; then flags="$flags -mno-red-zone"; fi
if has __linux__; then flags="$flags -fstack-clash-protection"; fi
if has __clang__; then
    if has __aarch64__; then flags="$flags -mno-outline"; fi
    flags="$flags -mllvm -inline-threshold=25 -mllvm -hotcoldsplit-threshold=1000000"
else
    flags="$flags -fno-partial-inlining -fno-ipa-icf -fno-devirtualize"
fi
# shellcheck disable=SC2086
echo $flags

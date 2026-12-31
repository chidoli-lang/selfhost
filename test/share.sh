#!/bin/sh
# share.sh <k>/<n>: keeps from the lines of standard input one of n shares, 1 to n. Together the
# shares are all lines. A test script takes too long in one piece on a machine with other work.
case ${1:-} in
[1-9]/[1-9] | [1-9]/[1-9][0-9] | [1-9][0-9]/[1-9][0-9]) ;;
*) echo "wrong share ${1:-}" >&2; exit 2 ;;
esac
[ "${1%/*}" -le "${1#*/}" ] || { echo "wrong share $1" >&2; exit 2; }
awk -v k="${1%/*}" -v n="${1#*/}" 'NR % n == k % n'

# Design of the third goal: the whole language

The third goal is that the compiler in `src/` takes in all of Chidoli. The [second goal](compiler.md) ended with a compiler
for its own source: 2,960 of the 5,407 official tests of v0.6.0 gave the same result, none a different one, and 2,447 used
something that it does not know.

Decided by the maintainer on 2027-01-02. The questions are those of the experiment: what is hard to write, hard to read, slow or
missing in the language? The parts that are left are those that no larger program here has used yet. **The compiler in Go stays the
official one.** This goal is no decision about that.

## Steps

| Step | Taken in |
| --- | --- |
| 11 | v0.6.1: section 38, lists and slices as fields of a struct. `src/` is changed to use them where they are the direct form, and speed and memory are measured before and after |
| 12, first half | Generic functions and types (24), vectors, and the functions of section 22 that need no lanes ([log](../log/12a-generics-and-math.md)) |
| 12 speed | Nothing. `--check` in less time and memory, by the form of the program and its data ([log](../log/12-speed.md)) |
| 12, second half | Maps (25) and columns |
| 13 | Lanes, with the functions of section 22 for them |
| 14 | External functions, resources, attempts, saves, bytes, `clock_ns`, and what else is `unsupported` then |
| 15 | A judgement: what the whole language showed, which detours are left, and what is proposed |

**Why a step for speed.** After the first half of step 12 the compiler had grown by a fifth, and each part had added a walk over all
nodes or a field to each row where that was the shortest way. Maps, columns and lanes will add more of both. So the form was put right
before them. The question stays that of the experiment: is the direct form in Chidoli also the fast one, and where it is not, why?

A step may move a feature to a later one, and says so here. Recording and replaying (18), leaving out proved checks (30), an
interpreter and a `build` of its own are not part of the goal; step 15 says what they would need.

## What stays

The [fixed points](compiler.md#fixed-points) hold: who writes and what it may read, the comparison with the official compiler, a
review by an agent that did not write the code, and a merge when the review is answered and all comparisons pass. What the program
does, its shape and its data stay described in [compiler.md](compiler.md), which each step brings up to date.

The versions of the language are taken between two steps, as before.

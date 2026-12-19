# Coverage

What the tests of version 0.1.0 cover, and how it was measured, on SBCL
2.6.11 at commit 97eb9b1, on 2026-12-19. [Testing](testing.md) says how
each script works.

The tests count as covering the library in four ways:

1. **Every exported symbol has a test.** The library exports 144
   symbols. `tests/export-table.lisp` names, for each, a test that
   mentions it, and the check `exports: every exported symbol has a test
   that mentions it` fails when one has none. Each also has
   documentation, which `packages: every symbol the library exports has
   documentation` checks.
2. **Every branch is taken both ways, or listed with its reason.**
   sb-cover counts the branches of everything under `src/` and `tests/`,
   the harness and the generators included.
3. **Every check has been seen to fail.** A table of deliberate breaks
   changes the code one place at a time, and each change must make the
   checks it names fail.
4. **The tests run on seven Lisps,** on Linux, and with SBCL on macOS
   and Windows; the [README](https://github.com/thephoeron/cl-structural-diff#implementations)
   has the results.

## Branches

```sh
sbcl --non-interactive --no-userinit --load tests/tools/coverage.lisp
```

2,306 of 2,318 branches were taken. The others are on 9 lines, each
listed in `tests/tools/unreached-branches.lisp` with its reason, and the
script fails on any branch that is not taken and not listed.

| File | Branches taken |
| --- | --- |
| `src/checks.lisp` | 46 of 46 |
| `src/description.lisp` | 78 of 78 |
| `src/edits.lisp` | 312 of 312 |
| `src/git.lisp` | 98 of 98 |
| `src/html.lisp` | 70 of 70 |
| `src/in-memory.lisp` | 24 of 24 |
| `src/matching.lisp` | 128 of 128 |
| `src/merge-view.lisp` | 150 of 150 |
| `src/merge.lisp` | 234 of 234 |
| `src/nodes.lisp` | 40 of 40 |
| `src/rendering.lisp` | 32 of 32 |
| `src/source-diff.lisp` | 246 of 246 |
| `src/source.lisp` | 269 of 272 |
| `src/text.lisp` | 118 of 118 |
| the tests, the harness and the generators | 461 of 470 |

The three branches of `src/source.lisp` not taken, and the nine in the
tests, are taken only on a Lisp whose characters stop at `#xFFFF`, as
ABCL and CMUCL, or whose structure readers keep no documentation, as ECL
and CLISP. [Testing](testing.md#branch-coverage-sbcl) lists them. A
branch is what sb-cover counts as one: it does not count every `and`,
`or` or `case` clause.

## Deliberate breaks

```sh
sbcl --non-interactive --no-userinit --load tests/tools/deliberate-breaks.lisp
```

The table, `tests/tools/break-table.lisp`, holds 910 breaks. Each was
caught, and each of the 669 checks is named by at least one break, so
each has been seen to fail.

## What is not measured

- The launchers in `bin/` and the scripts in `tests/tools/` are not
  under sb-cover. CI runs the launchers on every Lisp, and runs the git
  command and the merge driver under real git with SBCL.
- Coverage and the breaks are measured on SBCL only. The other Lisps run
  the same checks, but nothing counts which branches they take.
- LispWorks is not in continuous integration.

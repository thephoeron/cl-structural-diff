# Testing

The test suite is independent and has no dependencies. The system
`cl-structural-diff/tests` depends on `cl-structural-diff` and on nothing
else: no test framework, no other library. It brings its own small harness
in plain ANSI Common Lisp, in the package `cl-structural-diff/harness`
under `tests/harness/`. The harness does not use the library it helps to
test.

## Running the tests

From a Lisp, with the checkout where ASDF can find it:

```lisp
(asdf:test-system "cl-structural-diff")
```

From a shell, with a script that sets the exit status:

```sh
sbcl --non-interactive --no-userinit --load tests/tools/run-tests.lisp
```

The script prints the report, then `CL-STRUCTURAL-DIFF-TESTS-PASSED`, and
exits with status 0 only when every check passed. It exits with status 1 on
any failure or error. It is the one place where UIOP is used, for the exit
status, which standard Common Lisp has no way to set. The other Lisps take
the same file; the commands CI uses are in `.github/ci/`.

`(cl-structural-diff/tests:test-all :seed 7)` runs the suite under another
seed. The default seed is fixed (20261218), so a run is the same every time
and on every implementation. The report ends with the seed it ran under.

## The report

One line per check, `ok` or `FAIL`, then the group and the check's text.
A failed check is followed by its form and by any detail. Failures are
printed plainly with `format`, never through this library's own diff.

This is part of a real run on SBCL, after the tests were told to expect a
package the library doesn't have:

```
ok   conditions: the slots of diff-fallback default to NIL
FAIL packages: every package of the library exists
       form: (REMOVE-IF (FUNCTION FIND-PACKAGE) CL-STRUCTURAL-DIFF/TESTS::*LIBRARY-PACKAGES*)
       CL-STRUCTURAL-DIFF/NO-SUCH-LAYER
FAIL packages: the top-level package exports every symbol the layers export
       an error escaped the group
       package-does-not-exist: The name "CL-STRUCTURAL-DIFF/NO-SUCH-LAYER" does not designate any package.
       outside any trial
...
67 checks: 64 passed, 3 failed.
Seed 20261218.
```

The second failure shows an error that escaped its group: it is one failed
check, and the group's later checks did not run, which is why the count is
67 and not 71.

## Writing tests

A group is a named body of checks. An error, or any other serious
condition, that escapes a group counts as one failed check, named after the
check that was running, and ends that group only.

```lisp
(define-group arithmetic
  (check "addition commutes on small numbers"
         (= (+ 1 2) (+ 2 1)))
  (check-none "no number in the list is odd"
              (remove-if #'evenp '(2 4 6)))
  (check-trials "reversing twice gives the list back" (rng size :count 100 :max-size 20)
    (let ((list (loop repeat size collect (rng-below rng 10))))
      (equal list (reverse (reverse list))))))
```

- `check` passes when its form returns true.
- `check-none` passes when its form returns the empty list, and prints each
  item of the list otherwise.
- `signals-p` says whether calling a function signalled a condition of a
  type.
- `check-trials` runs its body `count` times with a random number generator
  and a size. Sizes rise from 0 to `max-size`. It stops at the first trial
  whose body returns false and reports that trial's seed and size. There is
  no shrinker yet. `(run-trial function seed size)` replays one trial.

The random number generator is SplitMix64 in integer arithmetic
(`make-rng`, `rng-next`, `rng-below`), so a seed gives the same numbers on
every implementation. The seed of a check's trials comes from the run's
seed, the group's name and the check's text.

## The harness tests itself first

The harness's own tests are self-tests (`define-self-test`): a name and a
body that returns true. `run-all` runs them before any group, and runs no
group unless every self-test passed, because a group's result means nothing
when the harness is wrong. The few lines that judge a self-test can't be
judged by themselves, so the group `bootstrap` tests those.

## Every exported symbol has a test

`tests/export-table.lisp` lists, for every exported symbol of the library
and of the harness, the groups and self-tests that test it. The group
`exports` walks the packages' external symbols against the table. It fails
when an exported symbol has no entry, when an entry names no test or a test
that doesn't exist, when a named test never mentions the symbol, and when
an entry is for a symbol that isn't exported.

"Mentions" is weaker than "tests": the check proves that the symbol appears
in the test's code, not that the test would notice the symbol misbehaving.
The deliberate breaks are what show that.

## Branch coverage (SBCL)

```sh
sbcl --non-interactive --no-userinit --load tests/tools/coverage.lisp
```

The script compiles the library and the tests with sb-cover's
instrumentation into `coverage/fasl/`, runs the suite, writes sb-cover's
HTML report to `coverage/`, and prints the branch counts per file. It ends
with `CL-STRUCTURAL-DIFF-COVERAGE-PASSED` and status 0 only when the tests
passed and every branch was taken both ways or is listed, with its reason,
in `tests/tools/unreached-branches.lisp`. An entry in that list that no
longer matches a branch fails the script too. The test system itself does
not load sb-cover.

It covers everything under `src/` and `tests/` except the scripts in
`tests/tools/`. A branch here is what sb-cover counts as one. It does not
count every `and`, `or` or `case` clause, so "every branch" claims no more
than sb-cover measures.

## Deliberate breaks (SBCL)

```sh
sbcl --non-interactive --no-userinit --load tests/tools/deliberate-breaks.lisp
```

A test that can't fail proves nothing. `tests/tools/break-table.lisp` is a
table of small wrong changes to the sources, each with the checks that must
then fail. The script applies them one at a time, each to a copy of the
sources under `.breaks/`, and runs the tests on the copy in a fresh SBCL. A
break is caught when every check it names failed and the run did not end as
a pass. The script ends with `CL-STRUCTURAL-DIFF-BREAKS-CAUGHT` and status
0 only when the unbroken sources pass, every break is caught, and every
check of the suite is named by at least one break.

A new check needs a break that makes it fail, or this script fails.

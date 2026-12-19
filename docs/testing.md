# Testing

The test suite is independent and has no dependencies. The system
`cl-structural-diff/tests` depends on `cl-structural-diff` and on nothing
else: no test framework, no other library. It brings its own small harness
in plain ANSI Common Lisp, in the package `cl-structural-diff/harness`
under `tests/harness/`, and its own generators of random trees, edits and
source text,
in the package `cl-structural-diff/generators` under `tests/generators/`.
Neither uses the library it helps to test.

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
ok   tree-generators: random-edits: no edits give the tree itself and no descriptions
FAIL packages: every package of the library exists
       form: (REMOVE-IF (FUNCTION FIND-PACKAGE) CL-STRUCTURAL-DIFF/TESTS::*LIBRARY-PACKAGES*)
       CL-STRUCTURAL-DIFF/NO-SUCH-LAYER
FAIL packages: the top-level package exports every symbol the layers export
       an error escaped the group
       package-does-not-exist: The name "CL-STRUCTURAL-DIFF/NO-SUCH-LAYER" does not designate any package.
       outside any trial
...
155 checks: 152 passed, 3 failed.
Seed 20261218.
```

The second failure shows an error that escaped its group: it is one failed
check, and the group's later checks did not run, which is why the count is
155 and not 160.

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

## Generators

The package `cl-structural-diff/generators` makes random trees and random
edits to them, for seeded trials. Its trees are plain s-expressions, not
nodes: it does not use the library. It has its own idea of what the
children of a tree are and of when two trees are the same, so a test can
hold the library's answer against it.

```lisp
(check-trials "node-equal agrees with the generators on edited trees"
    (rng size :count 100 :max-size 20)
  (let* ((tree (random-tree rng size))
         (edited (random-edits rng tree 3 4)))
    (eq (same-tree-p tree edited)
        (node-equal (node-from-object tree) (node-from-object edited)))))
```

| Function | What it gives |
| --- | --- |
| `(random-atom rng)` | One of a fixed pool of 26 atoms: `nil`, integers small and large, ratios, floats, characters, strings and symbols. |
| `(random-tree rng size)` | A random tree of at most `size` nodes: an atom, a proper list, a vector, or a dotted list whose tail is an atom other than `nil`. |
| `(tree-children tree)` | The children of a tree, as a new list. The tail of a dotted list is its last child. A string is a leaf. |
| `(tree-size tree)` | The number of nodes of a tree. |
| `(tree-paths tree)` | The path of every node, the root's first. A path is the list of child indexes from the root. |
| `(tree-ref tree path)` | The node at a path. |
| `(same-tree-p a b)` | True if two trees are the same: strings by `string=`, other leaves by `eql`. |
| `(edited-tree tree edit)` | The tree an edit makes of a tree. |
| `(random-edit rng tree size)` | One random edit: the new tree, and the description of the edit. |
| `(random-edits rng tree count size)` | `count` random edits, one after the other: the last tree, and the descriptions in order. |

An edit is described by plain data:

| Description | Effect |
| --- | --- |
| `(:replace path tree)` | The node at `path` becomes `tree`. |
| `(:insert path index tree)` | `tree` becomes child `index` of the node at `path`. |
| `(:delete path)` | The node at `path` goes. |
| `(:move path to index)` | The node at `path` is taken out, and then becomes child `index` of the node at `to`. |
| `(:wrap path)` | The node at `path` becomes a list of itself. |
| `(:unwrap path)` | The children of the node at `path` take its place. |

Every path is a path in the tree the edit is applied to, except the `to`
of a move, which is a path in that tree with the moved node taken out. In
a list of edits, each is applied to the result of the one before. No edit
changes the tree it is given. Children are added to and taken from proper
lists and vectors only, so a dotted list keeps its tail.

These descriptions are the generators' own. They are not the library's
[edit scripts](edits.md), and they don't have the same form: each edit
here is addressed against the tree the one before it made.

The generators are tested like the library: the group `tree-generators`
pins the trees and the edits that fixed seeds give, so a change to a
generator shows as a failure and a failing trial can be replayed on any
implementation.

### Source text

Three more functions of the same package make random Common Lisp source
text, for the trials of the [source front end](source.md) and the
[source diff](source-diff.md). Like the
others, they don't use the library: the reader is held to a description
of what the text holds, made before the text was printed.

| Function | What it gives |
| --- | --- |
| `(random-source rng size &key standard)` | The description of a random text of source with at most `size` nodes outside opaque regions. With `standard`, only the syntax `cl:read` reads with nothing defined and nothing evaluated: lists, vectors, plain symbols, integers, plain strings, `'` and `#'`, with white space and no comments. |
| `(source-text description)` | Two values: the text a description stands for, and the start and end of every node in code points, the root's first and the others in the order a reader meets them. |
| `(random-source-pair rng size &key standard)` | Two descriptions: a random one as `random-source` makes it, and the same after up to four random edits, each a child deleted, inserted, moved or replaced, or the trivia before a child changed. Their texts are a base and a target for the source diff. |

A description is a list `(kind label children before dot end)`: the kind
and label the reader should give the node, the descriptions of its
children, and its trivia as three lists of pieces, the form
[the source front end](source.md#trivia) gives. The text is made so that
the standard reader reads it as described: tokens are kept apart by white
space, a line comment is followed by a line end, and a block comment never
follows a token. Every kind of node and of trivia is drawn, opaque regions
included, and byte order marks, carriage returns and characters past
`#xFFFF` among them.

The group `source-properties` holds the reader to the generator: the tree
read from generated text is the one described, with every range where the
generator put it, the text round-trips, a change of layout alone gives an
equal tree, and on standard text the tree has the shape `cl:read` gives.
The group `source-generators` tests the generator itself, against answers
worked out by hand.

The group `source-diff-properties` holds the source diff to the same
pairs of texts: the whole script patches the base to the target exactly,
the plain inline view with layout gives back both texts once its marks
are taken out, and without layout the target but for white space, no mark
of the view without layout starts with white space, what no change covers
is the same text on both sides, every range's lines and columns agree
with its offsets, a part of a script patches to text that reads as the
tree `apply-edits` makes, and definitions put in another order give only
moves and `:trivia` edits. The group
`source-pair-generator` tests the generator of pairs.

The group `source-files` reads files: every `.lisp` and `.asd` file of the
checkout, which must round-trip with nothing opaque, and two files kept
for the purpose under `tests/fixtures/`, one in UTF-8 with a byte order
mark, CR LF line ends and characters past `#xFFFF`, and one in Latin-1.
`.gitattributes` keeps git from changing their line ends.

## The harness tests itself first

The harness's own tests are self-tests (`define-self-test`): a name and a
body that returns true. `run-all` runs them before any group, and runs no
group unless every self-test passed, because a group's result means nothing
when the harness is wrong. The few lines that judge a self-test can't be
judged by themselves, so the group `bootstrap` tests those.

## Every exported symbol has a test

`tests/export-table.lisp` lists, for every exported symbol of the library,
of the harness and of the generators, the groups and self-tests that test
it. The group
`exports` walks the packages' external symbols against the table. It fails
when an exported symbol has no entry, when an entry names no test or a test
that doesn't exist, when a named test never mentions the symbol, and when
an entry is for a symbol that isn't exported.

"Mentions" is weaker than "tests": the check proves that the symbol appears
in the test's code, not that the test would notice the symbol misbehaving.
The deliberate breaks are what show that.

## Strings and ASCII

LispWorks builds strings of base characters, whose codes are below 256,
when `with-output-to-string`, `make-string-output-stream` or
`make-string` is given no element type, and when `coerce`, `concatenate`,
`map`, `make-sequence` or `merge` is given the type `string` (LispWorks
User Guide and Reference Manual 8.1, sections 26.3.5 and 26.6). Such a
string can't hold a lambda. The other Lisps start with every character,
so no run of the tests there would show the fault.

So the group `strings` reads the source instead, with the library's own
source front end. It fails on any form in the library, the tests, the
test runner or `bin/git-diff.lisp` that builds a string in one of those
ways, called directly or through `apply` or `funcall`, and on any of
those files that is not ASCII, so that no Lisp's choice of encoding for a
source file matters. A test that needs a character past ASCII builds it
from its code, with `string-of-code-points`. The SBCL-only scripts in
`tests/tools/` are left out.

## Line ends

A Lisp writes a file of text with its system's line ends, and LispWorks on
Windows writes CR LF where SBCL writes LF. So a test that reads back
a file written as text, or compares output with a fixture, compares with
`same-text-p`, which reads CR LF and a CR alone as LF. The tests of how
the source front end keeps line ends still compare exactly: they read
fixtures that git keeps byte for byte (`.gitattributes` marks
`tests/fixtures/` as not text), or text the test builds itself.

## Scripts against the tree edit distance

```sh
sbcl --non-interactive --no-userinit --load tests/tools/ted-ratio.lisp
```

This script measures how close the scripts of `diff` come to the
shortest. For 1000 seeded random pairs of trees of up to 20 nodes, it
divides the cost of the script by the exact tree edit distance of Zhang
and Shasha. An insert costs the nodes it brings in, a delete the nodes it
takes away that no move carries out, a replace the nodes of both trees
less one, and a move 1. The tree edit distance has no moves, so a script
with a move can cost less than the distance, and a ratio under 1 is no
error.

The results on SBCL. The run uses only seeded random numbers and exact
rationals, so it should give the same figures on any Lisp, but that has
only been seen on SBCL:

| Arguments | Equal pairs | Least | Mean | Greatest | Below 1 | At 1 | Above 1 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| the defaults | 127 | 0.167 | 1.234 | 9.333 | 25 | 425 | 423 |
| `:budget 0` | 127 | 0.222 | 1.490 | 9.333 | 14 | 367 | 492 |

The worst ratios come from pairs whose roots can't be paired, such as a
dotted list that becomes a list, so the whole tree is replaced. These
numbers are a measure, not a promise. The promise the tests check is that
a script, with its moves counted as deletes and inserts, costs no less
than the distance.

## The round trip over Quicklisp (SBCL)

```sh
sbcl --non-interactive --no-userinit --load tests/tools/round-trip-corpus.lisp [count [seed]]
```

This script runs the round trip over real code. It reads the list of
releases of the latest Quicklisp dist, draws `count` of them (200 by
default) with the harness's generator seeded with `seed` (20261218 by
default), downloads each archive into `.corpus/`, checks its MD5 against
the dist's list, and unpacks it. Then it reads every `.lisp`, `.lsp`, `.cl`
and `.asd` file with `read-source-file` and writes it back with
`write-source`. No file is loaded or evaluated, and no third-party code goes
into the repository: git ignores `.corpus/`. It exits with status 0 only
when every file that is UTF-8 round-trips. It needs curl, tar and a
network, and uses SBCL's `run-program` and its contrib module sb-md5, so it
runs on SBCL only.

The results with the defaults, on SBCL 2.6.11 and the dist of 2026-11-29:

| Measure | Result |
| --- | --- |
| Files | 4,335, 45.2 MB, from 200 of 2,436 releases |
| Round-tripped | 4,330 |
| Not UTF-8 | 5 |
| Files with opaque regions | 140 |
| Opaque regions | 1,363: 1,302 unknown reader macros, 61 unparseable |
| Files that did not round-trip | 0 |

The opaque regions are code written for a readtable of its own: cxml's
`#/` and `#"..."`, quickutil's `#>`, MCL's `#_` and `#$`, strings like
`#?"..."` in the style of cl-interpol, roan's `#6!` and the like. Among the
unparseable ones are tokens of dots such as `...`, and a `#b"..."` that a
library redefines.

## The source diff over Quicklisp (SBCL)

```sh
sbcl --non-interactive --no-userinit --load tests/tools/diff-corpus.lisp [count [seed]]
```

This script runs the source diff over real changes. It takes the latest
Quicklisp dist and the one before it, keeps the projects whose release
changed between the two, and draws `count` of them (100 by default) with
the harness's generator seeded with `seed` (20261218 by default). It
downloads and unpacks both releases of each, as the round trip does, and
pairs the files that have the same path in both. For each pair whose text
changed, it diffs the two with `diff-source` and checks that
`patch-source` gives the newer text exactly, that `source-changes` and the
side-by-side view run, that the inline view gives back both texts once its
marks are taken out, where neither text holds a bracket that could make
the plain marks ambiguous (see
[`render-source-diff`](rendering.md#render-source-diff)), and that the
HTML of the inline view is well formed and gives back both texts once
its tags are taken out and its character references read. It exits
with status 0 only when every pair passed. The two scripts share their
code for Quicklisp, in `tests/tools/quicklisp.lisp`.

The results with every changed project (`count` 400), on SBCL 2.6.11,
between the dists of 2026-01-01 and 2026-11-29, for version 0.0.8:

| Measure | Result |
| --- | --- |
| Projects | 399 changed, all drawn |
| Files in both releases | 11,894 |
| Unchanged | 9,332 |
| Not UTF-8 | 0 |
| Diffed | 2,562 |
| Inline views taken apart | 1,699 |
| HTML views taken apart | 2,562 |
| Passed | 2,562 |
| Edits | 24,774 inserts, 9,703 deletes, 20,653 replaces, 17,174 moves, 61,172 `:trivia` edits |
| Time to diff | 11.8 s in all, 0.0046 s on average, 0.94 s at most |

The longest diffs were of two versions of lemmy-api's `definitions.lisp`,
of about half a million characters each, and of fset's `wb-trees.lisp`, of
about 300,000.
The times are one run's on a shared machine, and they don't count reading
the files.

## The output targets

The groups `description`, `level-markers`, `level-text`, `html`,
`html-properties`, `output-target-checks`, `level-details` and
`output-target-failures` test the [description](rendering.md#describe-diff)
and the four output targets on every Lisp:

- The description holds the definition, the level and the changes in
  reading order, and its parts give both texts, on hand-made cases and on
  random pairs of texts.
- Each target names the definition and the level, and shows wraps,
  unwraps, comments and layout as such. A wrap or an unwrap that can't be
  shown in place is an insert or a delete and moves on every target.
- The HTML of `tests/fixtures/git-old.lisp` and `git-new.lisp` is compared
  octet for octet with `tests/fixtures/html-expected.html`, so it is the
  same on every Lisp.
- On random pairs, the HTML is well formed and gives back both texts once
  its tags are taken out. A small checker in the tests, with no library,
  says whether HTML is well formed; it is tested on its own too.
- `check-output-targets` finds nothing wrong with the fixture or with
  random pairs, in both layouts, and it reports each kind of problem when
  it is handed a renderer that has it.

## The git command

The groups `git-command`, `git-fallbacks`, `git-line-diff`,
`git-options`, `git-mistakes` and `git-trials` test
[`git-diff`](git.md#git-diff) on every Lisp. They write the files they
diff under `.scratch/git/` in the checkout, which git ignores.

Three more checks run outside the suite. Continuous integration runs
`bin/cl-structural-diff-git` on each of the seven Lisps, with git
difftool's two words and with git's nine for a rename, and compares what
it prints with `tests/fixtures/git-expected.txt`. On Windows the
PowerShell script `tests/tools/launcher-check.ps1` does the same for
`bin/cl-structural-diff-git.ps1`, and for the merge driver, with
LispWorks unless told another Lisp ([the git command's page](git.md#on-windows)
says how to run it). It is the one script in `tests/tools/` that is not
Common Lisp: it checks a PowerShell script as PowerShell starts it, and
needs no Lisp but the one under test. CI runs it with SBCL. And on SBCL
a script runs the command under real git:

```sh
sbcl --non-interactive --no-userinit --load tests/tools/git-check.lisp
```

It makes a repository under `.scratch/git-check/`, sets it up as the
[git command's page](git.md) says, and makes a commit of every kind of
change git tells an external diff about: an edit with a move, an
addition, a deletion, a rename with an edit, a change of mode, a binary
file, a file that is not UTF-8, a change of white space alone, and a file
without the attribute. It checks what `git diff --cached`,
`git show --ext-diff` and `git log -p --ext-diff` print for each, that
options in the configured command reach it, a change in the work tree,
git difftool in both of its forms, and a conflict. Then it runs
`git log -p --ext-diff` over the history of the checkout, with every
`.lisp` and `.asd` file through the command, and checks that git exits
with status 0, that every Lisp got as far as the diff, and that no
structural diff failed. It needs git, named by the variable `GIT` if it
isn't on the path, and the history as deep as it is to be checked: CI
fetches all of it. It exits with status 0 only when every check passed.

The script also checks the [merge driver](git.md#the-merge-driver) in a
second repository, `.scratch/git-check/merge-repository/`, set up as the
page says: for each case it commits a base and two branches and runs
`git merge`. It checks a clean merge of two edits on one line, a moved
form with an edit of it, a conflict with its markers and labels, the
attribute `conflict-marker-size`, `--diff3`, a binary file, and a file
that is not UTF-8.

On 2026-12-19, with git 2.43 and SBCL 2.6.11, its 48 checks passed. Over
the 61 commits of the history then, 125 files with contents went through
the command, in 59.0 s: one, the fixture that is not UTF-8, as lines, and
none failed. In CI it ran with git 2.56.1, which names the other side of
a merge by its branch.

## Three-way merge

The groups `merge-scripts`, `merge-trees`, `merge-source`, `merge-lines`,
`merge-properties`, `merge-helpers` and `git-merge` test the
[merge](merge.md) and the merge driver on every Lisp.
`merge-properties` runs seeded trials: a change merged against an
unchanged side gives the change, two identical changes give one with no
conflict, edits that touch no common node merge as if made together, as
trees and as source text, swapping the sides gives the same tree, and any
three texts merge, with markers just when a conflict is kept. CI also runs
the merge driver on the seven Lisps with the files in `tests/fixtures/`
named `merge-*.lisp`, and compares the result with
`tests/fixtures/merge-expected.lisp`.

The groups `merge-description`, `merge-views` and `merge-target-checks`
test the [merge on the output targets](merge.md#the-merge-on-the-output-targets):
the side of each change, the conflicts and their lines, the four views
of a merge, and `check-merge-targets`. Their seeded trials merge random
texts made from one base and check that every target shows what the
description holds, that the conflicts are where `merge-source` writes
git's markers, and that the HTML is well formed.

On SBCL a script replays real merges:

```sh
sbcl --non-interactive --no-userinit --load tests/tools/merge-replay.lisp [count [seed]]
```

It clones the histories of `count` projects (20 unless given) of the
latest Quicklisp dist that have a repository on `gitlab.common-lisp.net`,
drawn with `seed` (7 unless given), into `.corpus/merge-replay/`. For
every merge commit, each `.lisp` or `.asd` file that both parents changed
is merged again, by `merge-source` and by `git merge-file`, and each
result is held against the file as it was committed. A committed merge
can hold changes of its own, so the counts are reported, not promised;
only an error in `merge-source` fails the script. Nothing is loaded or
evaluated from a repository.

On 2026-12-19, with SBCL 2.6.11 and git 2.43, the draw found 19 projects
with a repository there before it ran out of tries, and the script
replayed 134 files from three of them (the others, and this checkout, had
no merge that changed one Lisp file on both sides):

| | Same as the commit | Clean, but differs | Conflict |
| --- | --- | --- | --- |
| `merge-source` | 98 | 7 | 29 |
| `git merge-file` | 94 | 2 | 38 |

In 4 files git's merge of lines conflicted where `merge-source` gave the
commit exactly, and in none was it the other way round. Of the 7 clean
merges that differ from the commit, git conflicted on 5 and gave the same
text as `merge-source` on 2. All 7 were read by hand, and in each the
commit differs where the person who resolved the merge changed something
neither side had: twice kept an old name that one side had fixed, twice
left out a line or a dependency that one side had added, once took out
a form that neither side had touched, and twice changed only white space
or the line feed at the end of the file. The merges took 3.2 s in all.
A second run, with a new comment kept as a conflict, gave the same
counts in 2.7 s, and so did a third, for version 0.0.8, after the comments
that open a file became the file's, in 2.4 s.

## The example pages (SBCL)

The [example pages](examples/index.md) of the site are made by a script
from this repository's own history:

```sh
sbcl --non-interactive --no-userinit --load tests/tools/examples.lisp
```

It reads the files with `git show`, so it needs the whole history. It
writes each page of `docs/examples/` over, with
`docs/assets/css/cl-structural-diff.css`, the library's stylesheet. CI
runs it on SBCL and fails when the pages it writes differ from the ones
committed, so a change to how the library shows a diff comes with the
pages made again.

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
`tests/tools/`. The launcher in `bin/` is not covered: CI runs it
instead, as above. A branch here is what sb-cover counts as one. It does
not count every `and`, `or` or `case` clause, so "every branch" claims no
more than sb-cover measures.

Nine branches are listed. Two, in the source front end and in the
generator of source text, turn a code point into the two surrogates of
UTF-16 where the implementation's characters stop at `#xFFFF`, as on ABCL
and CMUCL. Two more, in the source front end's encoding of UTF-8, join
two such surrogates back into one code point. The other four are in the
tests of the source diff and of the git command, which count code points
or write UTF-8 on their own and so read a surrogate pair as one code
point where there can be one. SBCL's
characters reach `#x10FFFF`, so on SBCL these branches are taken one way
only. The ninth is in the check that every exported symbol has
documentation: it lets a function off only on a Lisp whose structure
readers keep no documentation, as ECL and CLISP, and SBCL's keep it. The
test runner prints
`char-code-limit` with the implementation, so a CI log shows which Lisps
take them the other way.

## Deliberate breaks (SBCL)

```sh
sbcl --non-interactive --no-userinit --load tests/tools/deliberate-breaks.lisp
```

A test that can't fail proves nothing. `tests/tools/break-table.lisp` is a
table of small wrong changes to the sources, each with the checks that must
then fail. The script applies them one at a time, each to a copy of the
sources under `.breaks/`, copied octet for octet so that the fixture that
is not UTF-8 stays as it is, and runs the tests on the copy in a fresh
SBCL. A
break is caught when every check it names failed and the run did not end as
a pass. The script ends with `CL-STRUCTURAL-DIFF-BREAKS-CAUGHT` and status
0 only when the unbroken sources pass, every break is caught, and every
check of the suite is named by at least one break.

A new check needs a break that makes it fail, or this script fails.

# cl-structural-diff

A portable library for structural diff, patch and three-way merge in Common
Lisp, at the start of its build. It will compare trees instead of lines: a
reindented form is no change, a wrapped form shows as a wrap, and a moved
definition shows as a move. It starts with Lisp code, read losslessly and
never evaluated, and works on in-memory s-expressions too. Edit scripts are
plain data that can be applied, inverted and applied in part. Version 0.1
is to include three-way merge and every output format: a marker tree, a
text view, ranges as data, and HTML with CSS. The roadmap after it adds
layered semantic comparison, and one syntax definition language that
extends the same core to free text, Markdown, LaTeX, other Lisp dialects
and other languages, with a fallback to more primitive diffs wherever a
structural one fails.

**Status: version 0.0.8, milestone 8 of the build plan. It can diff two
texts of Common Lisp source, show the diff inline or side by side, as HTML
with CSS, as a marker tree or as a list of changed ranges, patch the old
text into the new, and merge two versions made from one base, and git can
call it as an external diff and as a merge driver for Lisp files. Next is
the release of version 0.1.** What exists:

- the tree model: the node protocol, a content hash that does not depend
  on the implementation (within the limits [docs/nodes.md](docs/nodes.md)
  gives), and the equality of trees;
- a front end that makes trees from Lisp objects in memory, and objects
  back from trees;
- a source front end that reads Common Lisp source into a tree that keeps
  every comment and space, with a source range on every node, and writes
  it back to the same text: both branches of `#+` and `#-` are kept, `#.`
  is never evaluated, nothing is interned, and what can't be read is kept
  as opaque text;
- matching, and edit scripts with insert, delete, replace, move, wrap and
  unwrap, which can be applied, inverted, checked for overlap, and printed
  as plain data and read back;
- one description of a diff, from which four output targets are made,
  each naming the definition and the level it was made with: the marker
  tree, the text view, the changed ranges and HTML with CSS, with a check
  that they all show the same changes;
- the source diff: top-level forms paired by name, `#+` and `#-` guards
  included; a changed comment shown as a change of its own and a change of
  white space only when asked for; marks that hug what they mark; the
  text shown inline or side by side, with optional ANSI colour, as HTML,
  and the changed ranges as data for editors; a wrap or an unwrap shown as
  one change; and a patch of the old text that changes only what the edits touch;
- a command that git calls as an external diff, and git difftool's
  command, which shows each changed Lisp file as the source diff does, and
  falls back to git's line for a binary file and to a diff of lines for a
  file that is not UTF-8;
- three-way merge of two edit scripts, two trees or two texts of Common
  Lisp made from one base: every edit the other side doesn't conflict
  with is taken, a change of layout gives way to a change of code
  unless that would drop a new comment, each
  conflict is signalled with restarts to take ours, theirs, the base or
  both, and a conflict that is kept is written into the text with git's
  markers; two changes to opaque text, or to a form over the node budget,
  are merged by lines;
- a merge driver for git, in the same command, that merges Lisp files
  this way and falls back to a merge of lines for a file that is not
  UTF-8;
- the system definitions, the packages, the condition hierarchy, a test
  suite with no dependencies and its generators of random trees, edits and
  source text, the coverage and deliberate-break scripts, a round trip and
  a source diff over Quicklisp, a check of the git command under real
  git, a replay of real merges, and continuous integration.

The release of version 0.1 comes next, in milestone 9.

```lisp
(use-package '#:cl-structural-diff)

(defparameter *old* (node-from-object '(defun twice (n) (* 2 n))))
(defparameter *new* (node-from-object '(defun twice (n) (* n 2))))

(node-size *old*)            ; => 9
(node-equal *old* *new*)     ; => NIL
(node-equal *old* (node-from-object (list 'defun 'twice (list 'n) (list '* 2 'n))))
;; => T

(defparameter *script* (diff *old* *new*))
(render-markers *old* *script*)
;; => (:DIFF :DEFINITION NIL :LEVEL 1 :TREE (DEFUN TWICE (N) (* {+ N} 2 {- N})))
(node-equal (apply-edits *old* *script*) *new*)
;; => T

(defparameter *text* (format nil "(defun twice (n)~%  ;; Double it.~%  (* 2 n))~%"))
(string= (write-source (read-source *text*)) *text*)
;; => T
(node-equal (read-source *text*) (read-source "(defun twice (n) (* 2 n))"))
;; => T

(defparameter *changed* (format nil "(defun twice (n)~%  ;; Double it.~%  (* n 2))~%"))
(defparameter *source-script* (diff-source *text* *changed*))
(render-source-diff *text* *source-script* :context nil)
;; => "Compared as Common Lisp at level 1 (layout): 1 insertion and 1 deletion.
;;    (defun twice (n)
;;      ;; Double it.
;;      (* {+n+} 2 [-n-]))
;;    "
(render-html *text* *source-script* :title "twice")
;; => "<!DOCTYPE html> ..." a whole page, with its own stylesheet
(string= (patch-source *text* *source-script*) *changed*)
;; => T

(merge-source "(f 1) (g 1)" "(f 2) (g 1)" "(f 1) (g 2)")
;; => "(f 2) (g 2)", NIL, 0
```

For git, give Lisp files the diff attribute `lisp` and name the command
as that driver's ([docs/git.md](docs/git.md) has the rest):

```sh
echo '*.lisp diff=lisp' >> .gitattributes
git config diff.lisp.command /path/to/cl-structural-diff/bin/cl-structural-diff-git
git diff
git log -p --ext-diff
```

and to merge them, the merge attribute `lisp` and the merge driver:

```sh
echo '*.lisp merge=lisp' >> .gitattributes
git config merge.lisp.driver \
  "/path/to/cl-structural-diff/bin/cl-structural-diff-git --merge %O %A %B %L %P %S %X %Y"
```

- [PITCH.md](PITCH.md): the approved pitch, with the design, scope,
  portability approach and assumptions.
- [BUILD-PLAN.md](BUILD-PLAN.md): the implementation plan as milestones,
  features and tasks.
- [SURVEY.md](SURVEY.md): the novelty survey (metadata only) of prior art
  in Common Lisp and other languages.
- [docs/](docs/index.md): the documentation, one page per layer and per
  front end, a page on HTML, and a page on the tests.

## Loading

The library has no dependencies. Put the checkout where ASDF can find it,
then:

```lisp
(asdf:load-system "cl-structural-diff")
```

It is not in Quicklisp or Ultralisp.

## Tests

The test suite is independent, with no dependencies: it doesn't use a test
framework or any other library, because cl-falsify is to depend on this
library. It brings its own small harness and its own generators of random
trees, edits and source text, in plain ANSI Common Lisp.

```lisp
(asdf:test-system "cl-structural-diff")
```

From a shell, with an exit status:

```sh
sbcl --non-interactive --no-userinit --load tests/tools/run-tests.lisp
```

Two more scripts, for SBCL only, check the tests themselves. The first
measures branch coverage with sb-cover. The second applies a table of
deliberate breaks, one at a time, and fails unless the tests catch each
one.

```sh
sbcl --non-interactive --no-userinit --load tests/tools/coverage.lisp
sbcl --non-interactive --no-userinit --load tests/tools/deliberate-breaks.lisp
```

Two more, also for SBCL only, run over a seeded sample of Quicklisp
projects. The first reads them with the source front end and checks that
every file round-trips. The second diffs each changed file between two
dists and checks that the patch gives the newer text exactly. They
download the archives, check their MD5 and never load them.

```sh
sbcl --non-interactive --no-userinit --load tests/tools/round-trip-corpus.lisp
sbcl --non-interactive --no-userinit --load tests/tools/diff-corpus.lisp
```

One more, for SBCL only, runs the git command under real git, in a
repository it makes for every kind of change and over this checkout's
history, and runs the merge driver under `git merge`.

```sh
sbcl --non-interactive --no-userinit --load tests/tools/git-check.lisp
```

And one replays real merges from the histories of Quicklisp projects,
with the library and with git's merge of lines, and counts how often
each gives the merge that was committed.

```sh
sbcl --non-interactive --no-userinit --load tests/tools/merge-replay.lisp
```

[docs/testing.md](docs/testing.md) says what each one checks and how to
write a test.

## Implementations

Continuous integration runs the test suite on GitHub Actions, on Ubuntu
24.04, on seven implementations, each from its most recent binary release.
On each it also runs the git command through its launcher, as a diff and
as a merge driver, and compares its output with the expected one, and on
SBCL it runs the command under real git. Only SBCL has to pass for a run
to pass; every implementation shows its own result. These are the results
of the run of 2026-12-19 for version 0.0.8, commit 63ef125:

| Implementation | Version | `char-code-limit` | Result |
| --- | --- | --- | --- |
| SBCL | 2.6.11 (sbcl.org binary) | 1114112 | passed, 621 of 621 checks; git command and merge driver passed |
| Clozure CL | 1.14 (GitHub release) | 1114112 | passed, 621 of 621 checks; git command and merge driver passed |
| ECL | 21.2.1 (Ubuntu 24.04 package) | 1114112 | passed, 621 of 621 checks; git command and merge driver passed |
| ABCL | 1.9.2 (abcl.org binary) | 65536 | passed, 621 of 621 checks; git command and merge driver passed |
| Clasp | 3.0.1 nightly, build 432 (the Clasp developers' Ubuntu 24.04 package) | 1114112 | passed, 621 of 621 checks; git command and merge driver passed |
| CLISP | 2.49.93+ (Ubuntu 24.04 package) | 1114112 | passed, 621 of 621 checks; git command and merge driver passed |
| CMUCL | 21f (common-lisp.net binary) | 65536 | passed, 621 of 621 checks; git command and merge driver passed |

Branch coverage and the deliberate breaks are measured on SBCL only, and by
hand: they are not part of continuous integration yet. For version 0.0.8,
on SBCL 2.6.11, sb-cover reported 2,072 of 2,080 branches taken, with the 8
others listed because only Lisps whose characters stop at `#xFFFF`, ABCL
and CMUCL above, can take them, and the tests caught 810 of 810
deliberate breaks. Under real git (git 2.56.1 in that run), the 48 checks
of `tests/tools/git-check.lisp` passed, the merge driver's among them, and
the 161 `.lisp` and `.asd` files with contents in the 76 commits of the
history all went through the command, one of them, the fixture that is
not UTF-8, as lines. The replay of real merges is in
[docs/testing.md](docs/testing.md#three-way-merge).

## About this library

The library, its tests and its documentation were written by Claude
(Anthropic), which also wrote the pitch, the survey and the build plan.
"the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com> approved the
idea, directs the work milestone by milestone, and maintains the project.

## License

MIT. See [LICENSE](LICENSE).

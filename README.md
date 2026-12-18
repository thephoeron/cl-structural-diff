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

**Status: version 0.0.3, milestone 3 of the build plan. It can diff Lisp
objects in memory, but it can't read source text yet.** What exists:

- the tree model: the node protocol, a content hash that does not depend
  on the implementation (within the limits [docs/nodes.md](docs/nodes.md)
  gives), and the equality of trees;
- a front end that makes trees from Lisp objects in memory, and objects
  back from trees;
- matching, and edit scripts with insert, delete, replace, move, wrap and
  unwrap, which can be applied, inverted, checked for overlap, and printed
  as plain data and read back;
- the marker tree, which shows a script on its tree;
- the system definitions, the packages, the condition hierarchy, a test
  suite with no dependencies and its generators of random trees and edits,
  the coverage and deliberate-break scripts, and continuous integration.

The lossless source reader comes next, in milestone 4.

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
;; => (DEFUN TWICE (N) (* {+ N} 2 {- N}))
(node-equal (apply-edits *old* *script*) *new*)
;; => T
```

- [PITCH.md](PITCH.md): the approved pitch, with the design, scope,
  portability approach and assumptions.
- [BUILD-PLAN.md](BUILD-PLAN.md): the implementation plan as milestones,
  features and tasks.
- [SURVEY.md](SURVEY.md): the novelty survey (metadata only) of prior art
  in Common Lisp and other languages.
- [docs/](docs/index.md): the documentation, one page per layer and per
  front end, and a page on the tests.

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
trees and edits, in plain ANSI Common Lisp.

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

[docs/testing.md](docs/testing.md) says what each one checks and how to
write a test.

## Implementations

Continuous integration runs the test suite on GitHub Actions, on Ubuntu
24.04, on seven implementations, each from its most recent binary release.
Only SBCL has to pass for a run to pass; every implementation shows its own
result. These are the results of the run of 2026-12-18 for version 0.0.3,
commit 8e9681f:

| Implementation | Version | Result |
| --- | --- | --- |
| SBCL | 2.6.11 (sbcl.org binary) | passed, 272 of 272 checks |
| Clozure CL | 1.14 (GitHub release) | passed, 272 of 272 checks |
| ECL | 21.2.1 (Ubuntu 24.04 package) | passed, 272 of 272 checks |
| ABCL | 1.9.2 (abcl.org binary) | passed, 272 of 272 checks |
| Clasp | 3.0.1 nightly, build 432 (the Clasp developers' Ubuntu 24.04 package) | passed, 272 of 272 checks |
| CLISP | 2.49.93+ (Ubuntu 24.04 package) | passed, 272 of 272 checks |
| CMUCL | 21f (common-lisp.net binary) | passed, 272 of 272 checks |

Branch coverage and the deliberate breaks are measured on SBCL only, and by
hand: they are not part of continuous integration yet. For version 0.0.3,
on SBCL 2.6.11, sb-cover reported 618 of 618 branches taken, and the tests
caught 322 of 322 deliberate breaks.

## About this library

The library, its tests and its documentation were written by Claude
(Anthropic), which also wrote the pitch, the survey and the build plan.
"the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com> approved the
idea, directs the work milestone by milestone, and maintains the project.

## License

MIT. See [LICENSE](LICENSE).

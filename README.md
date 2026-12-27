<p align="center"><img src="docs/assets/images/cl-structural-diff-logo.svg" alt="" width="160"></p>

# cl-structural-diff

[![Quicklisp](https://quickdocs.org/badge/cl-structural-diff.svg)](https://quickdocs.org/cl-structural-diff)
[![CI](https://github.com/thephoeron/cl-structural-diff/actions/workflows/ci.yml/badge.svg)](https://github.com/thephoeron/cl-structural-diff/actions/workflows/ci.yml)
[![MIT License](https://img.shields.io/badge/license-MIT-blue.svg)](./LICENSE)

Structural diff, patch and three-way merge for Common Lisp code, in
portable Common Lisp with no dependencies. It compares trees instead of
lines: a reindented form is no change, a renamed variable changes only
the names, a form put around others can show as a wrap, and a moved
definition shows as a move. Lisp source is read losslessly and never
evaluated, so the patch changes only what changed, comments and spacing
included. In-memory s-expressions can be diffed the same way. Edit
scripts are plain data that can be applied, inverted and printed.

Version 0.1.0. A diff, or a merge with its conflicts, can be shown four
ways: a marker tree, a text view, a list of changed ranges for editors,
and HTML with CSS. git can call it as an external diff and as a merge
driver for Lisp files, on Linux, macOS and Windows. The
[documentation](https://thephoeron.github.io/cl-structural-diff/) has a
page for each part and [example pages](https://thephoeron.github.io/cl-structural-diff/examples/)
of diffs and merges of this repository's own files.

## Installing

The library is in [Quicklisp](https://www.quicklisp.org/beta/), and has no
dependencies:

```lisp
(ql:quickload "cl-structural-diff")
```

For changes made since Quicklisp's last release, add
[Ultralisp](https://ultralisp.org/), which follows this repository, to
Quicklisp:

```lisp
(ql-dist:install-dist "http://dist.ultralisp.org/" :prompt nil)
```

In a new session, the same `ql:quickload` loads the latest version. Quicklisp
then takes any other library that Ultralisp has from there too. If you would
rather not, clone this repository into `~/quicklisp/local-projects/`, and the
same form loads your copy instead.

Without Quicklisp, put a checkout where ASDF can find it and use
`(asdf:load-system "cl-structural-diff")`.

## Quick start

```lisp
(ql:quickload "cl-structural-diff")
(use-package '#:cl-structural-diff)
```

Diff two texts of Lisp, and show the diff:

```lisp
(defparameter *old* (format nil "(defun twice (n)~%  ;; Double it.~%  (* 2 n))~%"))
(defparameter *new* (format nil "(defun twice (n)~%  ;; Double it.~%  (* n 2))~%"))
(defparameter *script* (diff-source *old* *new*))

(render-source-diff *old* *script* :context nil)
;; => "Compared as Common Lisp at level 1 (layout): 1 insertion and 1 deletion.
;;    (defun twice (n)
;;      ;; Double it.
;;      (* {+n+} 2 [-n-]))
;;    "
(string= (patch-source *old* *script*) *new*)            ; => T
(render-html *old* *script* :title "twice")              ; => a whole HTML page
(source-changes *old* *script*)                          ; => the changed ranges
```

Merge two versions made from one base. A conflict is written with git's
markers, and the merge can be shown with the side of each change:

```lisp
(merge-source "(f 1) (g 1)" "(f 2) (g 1)" "(f 1) (g 2)")
;; => "(f 2) (g 2)", NIL, 0
(render-merge "(f 1) (g 1)" "(f 2) (g 1)" "(f 1) (g 2)" :context nil)
;; => "Merged as Common Lisp at level 1 (layout): 1 change from ours and 1 change from theirs.
;;    (f [-o 1-]{+o 2+}) (g [-t 1-]{+t 2+})"
```

Have git show the diffs of Lisp files this way, and merge them
([docs/git.md](docs/git.md) has the setup for Windows):

```sh
echo '*.lisp diff=lisp merge=lisp' >> .gitattributes
git config diff.lisp.command /path/to/cl-structural-diff/bin/cl-structural-diff-git
git config merge.lisp.driver \
  "/path/to/cl-structural-diff/bin/cl-structural-diff-git --merge %O %A %B %L %P %S %X %Y"
git diff
```

With Quicklisp's copy, `(asdf:system-relative-pathname "cl-structural-diff" "bin/")`
gives the folder, and `sh` has to go in front of the launcher's path:
[docs/git.md](docs/git.md#with-quicklisps-copy) says why.

## What it does

- Reads Common Lisp source into a tree that keeps every comment and
  space, with a source range on every node, and writes it back to the
  same text. Both branches of `#+` and `#-` are kept, `#.` is never
  evaluated, nothing is interned, and what can't be read is kept as
  opaque text.
- Makes trees from Lisp objects in memory, and objects back from trees,
  with a content hash that does not depend on the implementation.
- Matches two trees and makes an edit script of inserts, deletes,
  replaces, moves, wraps and unwraps, which can be applied, inverted,
  checked for overlap, and printed as plain data and read back.
- Diffs two texts of Lisp with the top-level forms paired by name, `#+`
  and `#-` guards included. A changed comment is a change of its own, and
  a change of white space shows only when asked for. The patch of the old
  text changes only what the edits touch.
- Describes each diff once and shows it on four targets: the marker
  tree, the text view inline or side by side with optional ANSI colour,
  the changed ranges as data, and HTML with CSS. A check tells whether
  all four show the same changes.
- Merges two edit scripts, two trees or two texts made from one base,
  taking every edit the other side doesn't conflict with. Each conflict
  is signalled with restarts to take ours, theirs, the base or both. A
  conflict that is kept is written with git's markers, and two changes
  to opaque text or to a form too big to match are merged by lines.
- Shows a merge on the same four targets, each change with its side and
  each conflict with the kept lines, our lines and their lines.
- Gives git an external diff, git difftool's command and a merge driver
  for Lisp files, with a launcher for POSIX shells and one for
  PowerShell.

## What it doesn't do

- It diffs Common Lisp source and Lisp objects in memory only. Other
  Lisp dialects, other languages and free text are on the roadmap.
- It compares at one semantic level: forms and tokens, with layout set
  apart. It doesn't know that two names are bound to the same variable,
  or what a macro expands to.
- It never evaluates or compiles the code it reads, so it can't tell
  what a read-time conditional is for in a given Lisp; it keeps both
  branches.
- The git command's output is for reading. It is not a patch that
  `git apply` takes.
- The merge view works on source text, and its text view is inline only.
  Conflict markers are written around whole lines.
- Each file git hands the command starts a Lisp, about 0.3 seconds with
  SBCL.

## Documentation and records

- [docs/](docs/index.md): the documentation, one page per layer and per
  front end, a page on HTML, a page on the tests, and the
  [example pages](docs/examples/index.md).
- [CHANGELOG.md](CHANGELOG.md): what each version added.
- [notes/](notes/build-history.md): how the library was built. The
  approved pitch, the survey of prior art, the build plan with its
  roadmap, and the history of each milestone.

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

Continuous integration runs the test suite on GitHub Actions: on Ubuntu
24.04 with seven implementations, each from its most recent binary
release, and with SBCL on macOS and on Windows. On each it also runs the
git command through its launcher, as a diff and as a merge driver, and
compares its output with the expected one: on Windows with the
PowerShell launcher, in both Windows PowerShell and PowerShell 7. With
SBCL it runs the command under real git, and on Linux it checks that the
example pages are up to date. Only the SBCL jobs have to pass for a run
to pass; every implementation shows its own result. These are the
results of the run of 2026-12-19 for version 0.1.0, commit 97eb9b1:

| Implementation | System | Version | `char-code-limit` | Result |
| --- | --- | --- | --- | --- |
| SBCL | Ubuntu 24.04 | 2.6.11 (sbcl.org binary) | 1114112 | passed, 669 of 669 checks; git command, merge driver and real git passed |
| SBCL | macOS 26.7.3, arm64 | 2.6.11 (Homebrew) | 1114112 | passed, 669 of 669 checks; git command, merge driver and real git passed |
| SBCL | Windows Server 2025 | 2.6.11 (sbcl.org installer) | 1114112 | passed, 669 of 669 checks; PowerShell launcher in both PowerShells, merge driver and real git passed |
| Clozure CL | Ubuntu 24.04 | 1.14 (GitHub release) | 1114112 | passed, 669 of 669 checks; git command and merge driver passed |
| ECL | Ubuntu 24.04 | 21.2.1 (Ubuntu 24.04 package) | 1114112 | passed, 669 of 669 checks; git command and merge driver passed |
| ABCL | Ubuntu 24.04 | 1.9.2 (abcl.org binary) | 65536 | passed, 669 of 669 checks; git command and merge driver passed |
| Clasp | Ubuntu 24.04 | 3.0.1 nightly, build 432 (the Clasp developers' Ubuntu 24.04 package) | 1114112 | passed, 669 of 669 checks; git command and merge driver passed |
| CLISP | Ubuntu 24.04 | 2.49.93+ (Ubuntu 24.04 package) | 1114112 | passed, 669 of 669 checks; git command and merge driver passed |
| CMUCL | Ubuntu 24.04 | 21f (common-lisp.net binary) | 65536 | passed, 669 of 669 checks; git command and merge driver passed |

LispWorks is not in continuous integration. With LispWorks Enterprise 8.1
on Windows, run by hand by the maintainer on 2026-12-19, the test suite
passed, 669 of 669 checks, at commit e717632, and
`tests/tools/launcher-check.ps1` passed its four checks at commit
9768817: the PowerShell launcher as a diff and as a merge driver, in
Windows PowerShell and in PowerShell 7. The shell launcher has not been
run with LispWorks.

Branch coverage and the deliberate breaks are measured on SBCL only, and
by hand; [docs/coverage.md](docs/coverage.md) has the details. For
version 0.1.0, on SBCL 2.6.11, sb-cover reported 2,306 of 2,318 branches
taken, with the others listed because SBCL can't take them: only Lisps
whose characters stop at `#xFFFF`, or whose structure readers keep no
documentation, can. The tests caught 910 of 910 deliberate breaks.
Under real git (git 2.56.1 on Linux and macOS, 2.56.1.windows.2 on
Windows), the 48 checks of `tests/tools/git-check.lisp` passed, the merge
driver's among them. On Linux the 236 `.lisp` and `.asd` files with
contents in the 102 commits of the history all went through the command,
one of them, the fixture that is not UTF-8, as lines. The replay of real
merges is in [docs/testing.md](docs/testing.md#three-way-merge).

## About this library

The library, its tests and its documentation were written by Claude
(Anthropic), which also wrote the pitch, the survey and the build plan.
"the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com> approved the
idea, directs the work milestone by milestone, and maintains the project.

## License

MIT. See [LICENSE](LICENSE).

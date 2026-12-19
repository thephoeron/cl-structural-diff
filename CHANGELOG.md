# Changelog

The versions of cl-structural-diff, newest first. The library follows
[Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html). Until
1.0.0, a minor version may change what the library exports.

## 0.1.0

The first release. Everything below is in it, and this version adds:

- The merge on the four output targets. `describe-merge` describes a
  merge of two texts made from one base once, and `render-merge-markers`,
  `render-merge`, `merge-changes` and `render-merge-html` show it as a
  marker tree, as text, as data and as HTML. Each change names the side it
  came from, ours, theirs or both, and each conflict shows in its place
  with the lines the merge keeps and our lines and their lines.
  `check-merge-targets` checks that the four agree.
- `change-side`, `marker-side` and the structure `conflict-region`, which
  the merge targets use.
- The git command on Windows: `bin/cl-structural-diff-git.ps1`, for
  Windows PowerShell 5.1 and PowerShell 7. Both launchers can start
  LispWorks. `tests/tools/launcher-check.ps1` checks the PowerShell
  launcher on a Windows computer, with LispWorks unless told another Lisp.
- Continuous integration with SBCL on macOS and on Windows, and a check
  that the example pages are up to date.
- Example pages of diffs and merges of this repository's own files, on
  the documentation site.

Fixed:

- git for Windows names a missing side of a diff `nul`, not `/dev/null`;
  the git command now takes either on Windows.
- A merge in which both sides gave a form the same new layout, and moved
  it into new forms that conflict, signalled an `edit-error`. The layout
  now gives way, as other new layout does.
- On LispWorks, which builds strings of base characters unless told
  otherwise, the tests failed to load with a type error on a lambda, and
  the library could fail the same way on text with a character past
  Latin-1. Every string the library and its tests build now has the
  element type `character`, and a check reads the source to keep it so.

## 0.0.8 (2026-12-19)

One description of a diff, `describe-diff`, from which all four output
targets are made: the marker tree, the text view, the changed ranges and
HTML with CSS (`render-html`). `check-output-targets` checks that they
agree.

## 0.0.7 (2026-12-19)

Three-way merge: `merge-scripts`, `merge-trees` and `merge-source`, with
the condition `merge-conflict` and restarts to take ours, theirs, the
base or both. A conflict that is kept is written with git's markers. The
git command became a merge driver too (`--merge`).

## 0.0.6 (2026-12-18)

The git command, `bin/cl-structural-diff-git`, which git calls as an
external diff and git difftool calls with two files.

## 0.0.5 (2026-12-18)

The source diff: `diff-source`, `patch-source`, `render-source-diff` and
`source-changes`, with top-level forms paired by name, comments and
layout as `:trivia` edits, and the text view inline or side by side.

## 0.0.4 (2026-12-18)

The source front end: `read-source` and `write-source`, which read Common
Lisp source into a tree that keeps every character and write it back.

## 0.0.3 (2026-12-18)

Matching and edit scripts: `diff`, `apply-edits`, `invert`, the overlap
of scripts, printing them as data, and the marker tree.

## 0.0.2 (2026-12-18)

The tree model and the in-memory front end: nodes, their hash and
equality, and trees made from Lisp objects and back.

## 0.0.1 (2026-12-18)

The system, the packages, the conditions, the test harness, the coverage
and deliberate-break scripts, and continuous integration on seven Lisps.

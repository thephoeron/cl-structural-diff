# cl-structural-diff documentation

The library is at version 0.0.8: the skeleton, the test harness, the tree
model, the in-memory front end, matching and edit scripts, the source
reader, the source diff, the git command, three-way merge and the four
output targets (milestones 1 to 8 of [BUILD-PLAN.md](../BUILD-PLAN.md)). It can make trees from Lisp
objects and from Common Lisp source text, write source trees back to the
same text, diff two trees, apply the edit script, undo it, print it as
plain data and show it as a marker tree. For two texts of Common Lisp it
can show the diff inline or side by side, as HTML, or as a list of
changed ranges, each naming the definition and the level it was made
with, and patch the old text into the new. It merges two versions made from one
base, as trees or as source text, and git can call it as an external diff
and as a merge driver for Lisp files. Next is the release of version
0.1, in milestone 9. These pages grow with each milestone.

The library is in layers, one package each, with one more package for each
front end. The top-level package `cl-structural-diff` exports every symbol
the others export, so code that uses the library needs only that one.

| Page | Package | State |
| --- | --- | --- |
| [Conditions](conditions.md) | `cl-structural-diff/conditions` | The hierarchy: the errors and the fallback signal. |
| [Nodes](nodes.md) | `cl-structural-diff/nodes` | The node protocol, the standard node, hashing and the equality of trees. |
| [The in-memory front end](in-memory.md) | `cl-structural-diff/in-memory` | Trees from Lisp objects, and objects back from trees. |
| [The source front end](source.md) | `cl-structural-diff/source` | Trees from Common Lisp source that keep every character, and the text back from trees. |
| [Matching](matching.md) | `cl-structural-diff/matching` | How two trees are matched, semantic levels and similarity. |
| [Edits](edits.md) | `cl-structural-diff/edits` | Edit scripts: `diff`, `apply-edits`, `invert`, overlap, printing. |
| [Rendering](rendering.md) | `cl-structural-diff/rendering` | The description of a diff that every output target is made from, the marker tree, the text view, the changed ranges and the check of all four. |
| [HTML](html.md) | `cl-structural-diff/rendering` | HTML and CSS output, its class names and its stylesheet. |
| [The source diff](source-diff.md) | `cl-structural-diff/source-diff` | The diff of two texts of Common Lisp, and the patch of the text. |
| [Three-way merge](merge.md) | `cl-structural-diff/merge` | The merge of two edit scripts, of two trees and of two texts of Common Lisp, with conflicts and their restarts, and a merge shown on the four output targets. |
| [The git command](git.md) | `cl-structural-diff/git` | The command git calls as an external diff and as a merge driver, and git difftool's command, with their setup on Linux, macOS and Windows. |
| [Testing](testing.md) | `cl-structural-diff/tests`, `cl-structural-diff/harness`, `cl-structural-diff/generators` | The harness, the generators of trees, edits and source text, the runner, the coverage script, the deliberate-break script, the measure against the tree edit distance, the round trip and the source diff over Quicklisp, the git command under real git, and merges replayed from real repositories. |

[Examples](examples/index.md) shows diffs and merges of this
repository's own Lisp files, as the library shows them in HTML.

## Loading

The library has no dependencies. With the checkout where ASDF can find it:

```lisp
(asdf:load-system "cl-structural-diff")
(asdf:test-system "cl-structural-diff")
```

## A first look

```lisp
(defpackage #:my-code
  (:use #:cl #:cl-structural-diff))
(in-package #:my-code)

(defparameter *old* (node-from-object '(defun twice (n) (* 2 n))))
(defparameter *new* (node-from-object '(defun twice (n) (* n 2))))

(node-size *old*)                                   ; => 9
(node-equal *old* *new*)                            ; => NIL
(node-equal (aref (node-children *old*) 2)
            (aref (node-children *new*) 2))         ; => T
(= (node-hash *old*) (node-hash *new*))             ; => NIL

(defparameter *script* (diff *old* *new*))
(render-markers *old* *script*)
;; => (:DIFF :DEFINITION NIL :LEVEL 1 :TREE (DEFUN TWICE (N) (* {+ N} 2 {- N})))
(node-equal (apply-edits *old* *script*) *new*)     ; => T
```

Source text reads into a tree that keeps every comment and space and writes
back to the same text. Layout doesn't count for equality:

```lisp
(defparameter *text* (format nil "(defun twice (n)~%  ;; Double it.~%  (* 2 n))~%"))

(string= (write-source (read-source *text*)) *text*)    ; => T
(node-equal (read-source *text*)
            (read-source "(defun twice (n) (* 2 n))"))   ; => T
```

The source diff shows what changed on the text itself, and patches it:

```lisp
(defparameter *changed* (format nil "(defun twice (n)~%  ;; Double it.~%  (* n 2))~%"))
(defparameter *source-script* (diff-source *text* *changed*))

(render-source-diff *text* *source-script* :context nil)
;; => "Compared as Common Lisp at level 1 (layout): 1 insertion and 1 deletion.
;;    (defun twice (n)
;;      ;; Double it.
;;      (* {+n+} 2 [-n-]))
;;    "
(string= (patch-source *text* *source-script*) *changed*)   ; => T
```

Git shows its diffs of Lisp files the same way once two settings name
the [git command](git.md):

```sh
echo '*.lisp diff=lisp' >> .gitattributes
git config diff.lisp.command /path/to/cl-structural-diff/bin/cl-structural-diff-git
git diff
```

Two versions of a text made from one base [merge](merge.md), with git's
markers where they conflict:

```lisp
(merge-source "(f 1) (g 1)" "(f 2) (g 1)" "(f 1) (g 2)")
;; => "(f 2) (g 2)", NIL, 0
```

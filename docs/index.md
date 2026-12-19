# cl-structural-diff documentation

The library is at version 0.0.6: the skeleton, the test harness, the tree
model, the in-memory front end, matching and edit scripts, the source
reader, the source diff and the git command (milestones 1 to 6 of
[BUILD-PLAN.md](../BUILD-PLAN.md)). It can make trees from Lisp objects and
from Common Lisp source text, write source trees back to the same text,
diff two trees, apply the edit script, undo it, print it as plain data and
show it as a marker tree. For two texts of Common Lisp it can show the diff
inline or side by side, list the changed ranges, and patch the old text
into the new, and git can call it as an external diff for Lisp files.
Next is three-way merge, in milestone 7. These pages grow with each
milestone.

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
| [Rendering](rendering.md) | `cl-structural-diff/rendering` | The marker tree. |
| [The source diff](source-diff.md) | `cl-structural-diff/source-diff` | The diff of two texts of Common Lisp: shown inline or side by side, as changed ranges, and as a patch to the text. |
| [The git command](git.md) | `cl-structural-diff/git` | The command git calls as an external diff, and git difftool's command, with its setup. |
| [Testing](testing.md) | `cl-structural-diff/tests`, `cl-structural-diff/harness`, `cl-structural-diff/generators` | The harness, the generators of trees, edits and source text, the runner, the coverage script, the deliberate-break script, the measure against the tree edit distance, the round trip and the source diff over Quicklisp, and the git command under real git. |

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
;; => (DEFUN TWICE (N) (* {+ N} 2 {- N}))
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
;; => "(defun twice (n)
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

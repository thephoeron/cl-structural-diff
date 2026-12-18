# cl-structural-diff documentation

The library is at version 0.0.4: the skeleton, the test harness, the tree
model, the in-memory front end, matching and edit scripts, and the source
reader (milestones 1 to 4 of [BUILD-PLAN.md](../BUILD-PLAN.md)). It can make
trees from Lisp objects and from Common Lisp source text, write source
trees back to the same text, diff two trees, apply the edit script, undo
it, print it as plain data and show it as a marker tree. It can't yet show
a diff of source as text or patch source: that is milestone 5. These pages
grow with each milestone.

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
| [Testing](testing.md) | `cl-structural-diff/tests`, `cl-structural-diff/harness`, `cl-structural-diff/generators` | The harness, the generators of trees, edits and source text, the runner, the coverage script, the deliberate-break script, the measure against the tree edit distance and the round trip over Quicklisp. |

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

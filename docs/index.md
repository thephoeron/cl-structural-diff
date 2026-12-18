# cl-structural-diff documentation

The library is at version 0.0.2: the skeleton, the test harness, the tree
model and the in-memory front end (milestones 1 and 2 of
[BUILD-PLAN.md](../BUILD-PLAN.md)). It can make trees from Lisp objects,
hash them and say whether two are equal. There is nothing to diff with
yet. These pages grow with each milestone.

The library is in layers, one package each, with one more package for each
front end. The top-level package `cl-structural-diff` exports every symbol
the others export, so code that uses the library needs only that one.

| Page | Package | State |
| --- | --- | --- |
| [Conditions](conditions.md) | `cl-structural-diff/conditions` | The hierarchy, with the two errors the tree model signals. |
| [Nodes](nodes.md) | `cl-structural-diff/nodes` | The node protocol, the standard node, hashing and the equality of trees. |
| [The in-memory front end](in-memory.md) | `cl-structural-diff/in-memory` | Trees from Lisp objects. |
| [Matching](matching.md) | `cl-structural-diff/matching` | Stub: the package exports nothing yet. |
| [Edits](edits.md) | `cl-structural-diff/edits` | Stub: the package exports nothing yet. |
| [Testing](testing.md) | `cl-structural-diff/tests`, `cl-structural-diff/harness`, `cl-structural-diff/generators` | The harness, the generators, the runner, the coverage script and the deliberate-break script. |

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
```

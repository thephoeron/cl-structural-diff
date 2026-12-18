# Edits

Package `cl-structural-diff/edits`. The top-level package
`cl-structural-diff` exports the same symbols.

An edit script says how to make one tree, the base, into another, the
target. This page covers what a script holds and the operations on it:
`diff` makes one, `apply-edits` applies one, `invert` undoes one,
`edits-overlap-p` says whether two edits get in each other's way, and
`script-to-sexp` and `sexp-to-script` print a script as plain data and
read it back.

```lisp
(defparameter *old* (node-from-object '(defun twice (n) (* 2 n))))
(defparameter *new* (node-from-object '(defun twice (n) (* n 2))))
(defparameter *script* (diff *old* *new*))

(mapcar #'edit-kind (script-edits *script*))     ; => (:INSERT :DELETE)
(object-from-node (apply-edits *old* *script*))   ; => (DEFUN TWICE (N) (* N 2))
(object-from-node
 (apply-edits *new* (invert *script* *old*)))     ; => (DEFUN TWICE (N) (* 2 N))
```

## What a script holds

A script is a list of edits, in order, and a list of equal regions.

There are five kinds of edit:

| Kind | What it does |
| --- | --- |
| `:insert` | A new subtree goes into a gap. |
| `:delete` | A subtree goes, except what a move takes out of it first. |
| `:replace` | A whole subtree is put in the place of another. |
| `:move` | A subtree goes from its place to a gap. |
| `:trivia` | A node takes new trivia, wherever it ends up. |

`diff` makes `:trivia` edits only when it is asked to, and
[`diff-source`](source-diff.md#diff-source) always asks.

Every edit is addressed against the base, never against what an earlier
edit made. So edits that don't overlap (see `edits-overlap-p`) can be
applied on their own, without the rest of the script.

- A **path** is a list of child indexes from the root: `()` is the root,
  and `(3 2)` is the third child of the fourth child of the root.
- A **place** is where an insert or a move lands: a gap among the children
  of a node of the base, written `(:at path gap)`. Gap 0 is before the
  first child, and gap N is after the last of N. Edits that land in one gap
  land in the order of the script.
- A move may also land inside the tree an insert brings in, written
  `(:in k path gap)`. `k` is the position of that insert in the list of
  edits, and `path` is taken in the inserted tree. When the insert is not
  among the edits applied, the move lands where the insert would have.

A **wrap** puts a new node around some nodes of the base: it is the insert
of a node with no children of its own, and the moves that put the nodes
into it. An **unwrap** takes a node away and leaves its children in its
place: it is the delete of the node, and the moves of its children. Each of
those edits has the shape `:wrap` or `:unwrap`, so a reader can tell them
from an ordinary insert, delete or move.

An **equal region** is a subtree of the base that is equal to a subtree of
the target: the two paths, and whether their trivia differ. At level 1 a
change of trivia alone is a change of layout and is no edit, so the region
says so instead. With `:trivia` edits asked for, the change is an edit as
well.

Every edit and every region has a **provenance**: how it was made.

| Part | Value |
| --- | --- |
| definition | Whatever the caller passed to `diff` as `:definition`, or `nil`. |
| granularity | `:node` in this version. |
| level | The semantic level the edit was made at. |
| fallback | The reason a more primitive comparison was used, or `nil`. In this version the only reason is `:over-budget`. |

## diff

Function. `(diff base target &key definition (min-size 2) (threshold 1/2) (budget 64) (level 1) key trivia)`

The edit script that makes the tree whose root is the node `base` into the
tree whose root is the node `target`. [Matching](matching.md) says how the
nodes are paired.

- `definition` is any object. It is recorded in every provenance.
- `min-size` is the smallest subtree, in nodes, that is matched wherever it
  sits. A smaller one that moves to another parent is deleted and
  inserted instead.
- `threshold` is the least `similarity` at which two subtrees in a gap over
  the budget are paired.
- `budget` is the most nodes a gap may hold for the exact tree edit
  distance. With a budget of 0, every gap is matched by similarity.
- `level` is the semantic level, a level that has a method on
  `level-equal-p`.
- `key` is `nil` or a function of a node. It gives each child of the two
  roots a key, compared by `equal`, and children with the same key are
  paired before anything else (see [Matching](matching.md)). A key of `nil`
  says that the child has none. This is how `diff-source` pairs top-level
  forms by name.
- `trivia`, when true, has the script give each node that stays the trivia
  of the node it stands for: a `:trivia` edit for each whose trivia
  differs. Without it a change of trivia alone is no edit.

```lisp
(defun key-of (node)
  (let ((children (node-children node)))
    (and (> (length children) 1) (node-label (aref children 1)))))

(defparameter *a* (node-from-object '((def f 1) (def g 2))))
(defparameter *b* (node-from-object '((def g 1) (def f 2))))

(mapcar (lambda (edit) (list (edit-kind edit) (edit-path edit)))
        (script-edits (diff *a* *b*)))
;; => ((:REPLACE (0 1)) (:REPLACE (1 1)))
;;    the names are swapped
(mapcar (lambda (edit) (list (edit-kind edit) (edit-path edit)))
        (script-edits (diff *a* *b* :key #'key-of)))
;; => ((:MOVE (1)) (:REPLACE (1 2)) (:REPLACE (0 2)))
;;    G moves in front of F, and the numbers change
```

A replace made because a gap was over the budget signals
[`diff-fallback`](conditions.md) with the reason `:over-budget`, and its
provenance says so too. The signal returns unless a handler transfers
control, so it never stops `diff`.

An error of type `structural-diff-type-error` is signalled when `base` or
`target` is not a node, `min-size` is not a positive integer, `threshold`
is not a real from 0 to 1, `budget` is not a non-negative integer, `key`
is neither `nil` nor a function designator, or `level` is not a level.

## apply-edits

Function. `(apply-edits base script)`

The tree that `script`, an edit script or a list of edits, makes of the
tree whose root is the node `base`. `base` is not changed, and the new tree
shares with it the subtrees that are not changed.

An error of type [`edit-error`](conditions.md) is signalled when the edits
don't fit `base`. Its reason is one of these:

| Reason | What is wrong |
| --- | --- |
| `:malformed` | An edit is not of the right shape. |
| `:no-such-node` | A path leads to no node. |
| `:out-of-range` | A gap is past the last child. |
| `:twice` | Two edits act on one node, or one edit is there twice. A `:trivia` edit and a move of one node are the exception. |
| `:root` | An edit other than a replace acts on the root. |
| `:inside-removed` | An edit acts on, or lands at, what another deletes or replaces. A move out of a deleted node is the exception. A `:trivia` edit may not act on a node that is deleted or replaced either. |
| `:cycle` | A move lands inside the node it moves. |

An error of type `structural-diff-type-error` is signalled when `base` is
not a node or `script` is neither a script nor a list.

## invert

Function. `(invert script base)`

The edit script that undoes `script`, an edit script or a list of edits
that applies to the tree whose root is the node `base`. The new script
applies to the tree `script` makes of `base`, and makes `base` of it,
trivia included: it gives back old trivia with `:trivia` edits. It keeps
the definition and the level of the first edit or region of `script`. It
signals the same errors as `apply-edits`.

## edits-overlap-p

Function. `(edits-overlap-p a b)`

True if the edits `a` and `b`, of scripts against the same base, overlap.
Two edits overlap when:

- both act on one node, except a `:trivia` edit and a move of that node,
  which apply together;
- one lands at or under a node the other deletes or replaces;
- one acts on a node under one the other deletes or replaces, except a
  move out of a deleted node;
- or one is a move that lands inside the tree the other inserts.

Edits that don't overlap can be applied together. The test is
conservative: it says two edits overlap whenever it can't be sure that
they don't. The three-way merge of milestone 7 will be built on it.

## script-to-sexp

Function. `(script-to-sexp script)`

`script`, an edit script, as plain data that prints readably under
standard I/O syntax:

```lisp
(script-to-sexp (diff (node-from-object '(x a b y))
                      (node-from-object '(x (a b) y))))
;; => (:EDIT-SCRIPT
;;     ((:INSERT NIL (:AT NIL 1) (:NODE :LIST NIL NIL) :WRAP
;;       (:PROVENANCE NIL :NODE 1 NIL))
;;      (:MOVE (1) (:IN 0 NIL 0) NIL :WRAP (:PROVENANCE NIL :NODE 1 NIL))
;;      (:MOVE (2) (:IN 0 NIL 0) NIL :WRAP (:PROVENANCE NIL :NODE 1 NIL)))
;;     ((:REGION (0) (0) NIL (:PROVENANCE NIL :NODE 1 NIL))
;;      (:REGION (1) (1 0) NIL (:PROVENANCE NIL :NODE 1 NIL))
;;      (:REGION (2) (1 1) NIL (:PROVENANCE NIL :NODE 1 NIL))
;;      (:REGION (3) (2) NIL (:PROVENANCE NIL :NODE 1 NIL))))
```

- A script is `(:edit-script (edit ...) (region ...))`.
- An edit is `(kind path place tree shape provenance)`. For a `:trivia`
  edit, `tree` is the new trivia itself, and `place` and `shape` are
  `nil`.
- A tree is `(:node kind label (child ...))`, with `:source-range` and
  `:trivia` after it when they are not `nil`.
- A region is `(:region base-path target-path layout-changed-p provenance)`.
- A provenance is `(:provenance definition granularity level fallback)`.

Labels, definitions, source ranges and trivia must be strings,
characters, numbers, interned symbols, or lists of them. Anything else, and
a node with a label test, signals an error of type
`structural-diff-type-error`, because it would not read back.

## sexp-to-script

Function. `(sexp-to-script form)`

The edit script that `form`, as `script-to-sexp` gives it, stands for. A
form of another shape signals an `edit-error` with the reason `:malformed`
and the part of `form` that is wrong.

## The data

The structures are read-only: make them with `diff` or `sexp-to-script`,
and read them with these functions.

| Type | Readers |
| --- | --- |
| `edit-script` | `script-edits`, `script-regions` |
| `edit` | `edit-kind`, `edit-path`, `edit-place`, `edit-tree`, `edit-shape`, `edit-provenance` |
| `equal-region` | `region-base-path`, `region-target-path`, `region-layout-changed-p`, `region-provenance` |
| `provenance` | `provenance-definition`, `provenance-granularity`, `provenance-level`, `provenance-fallback` |

`edit-tree` is the node an insert or a replace brings in, the new trivia
of a `:trivia` edit, or `nil`. `edit-place` is `nil` for a delete, a
replace and a `:trivia` edit, and `edit-path` is `nil` for an insert.

To see a script on its tree, use [`render-markers`](rendering.md).

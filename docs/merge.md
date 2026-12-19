# Three-way merge

Package `cl-structural-diff/merge`. The top-level package
`cl-structural-diff` exports the same symbols.

A three-way merge takes a base and two versions made from it, ours and
theirs, and makes one version with the changes of both. The library
merges the two edit scripts that [`diff`](edits.md#diff) makes from the
base: it takes every edit that the other side doesn't conflict with.

```lisp
(defparameter *base* (format nil "(defun area (r)~%  (* pi r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%"))
(defparameter *ours* (format nil "(defun area (r)~%  (* pi (expt r 2)))~%~%(defun perimeter (r)~%  (* 2 pi r))~%"))
(defparameter *theirs* (format nil "(defun perimeter (r)~%  \"The perimeter of a circle.\"~%  (* 2 pi r))~%~%(defun area (r)~%  (* pi r r))~%"))

(merge-source *base* *ours* *theirs*)
```

Ours changed the body of `area`. Theirs moved `perimeter` to the top and
gave it a documentation string. The merge has both, with no conflict:

```
(defun perimeter (r)
  "The perimeter of a circle."
  (* 2 pi r))

(defun area (r)
  (* pi (expt r 2)))
```

When both sides change the same thing differently, that is a conflict.
[`merge-source`](#merge-source) writes it into the text with git's
markers:

```lisp
(merge-source *base*
              (format nil "(defun area (r)~%  (* 3.1416 r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%")
              (format nil "(defun area (r)~%  (* 3.14 r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%"))
```

```
(defun area (r)
<<<<<<< ours
  (* 3.1416 r r))
=======
  (* 3.14 r r))
>>>>>>> theirs

(defun perimeter (r)
  (* 2 pi r))
```

## What conflicts

An edit both sides made the same way is taken once. Two edits, one from
each side, conflict when

- both act on the same node, except a move of a node on one side and new
  layout for it on the other;
- one acts on a node, or lands in it, under a node the other side deletes
  or replaces, with no node moved out in between (a move out of a node the
  other side deletes conflicts too);
- both land in the same gap, unless the two sides land the same things
  there in the same order, because the order can't be known;
- each is a move that lands inside the node the other moves.

Some edits of one side go together, so that a conflict takes all of them
or none:

- a move into a node that the same side inserts goes with the insert;
- a move out of a node that the same side deletes goes with the delete,
  as the parts of an unwrap do;
- an edit under a node that the same side moves goes with the move when
  the other side deletes or replaces a node above it;
- new layout for a node goes with what the same side takes away, or
  lands, just before the node, because the white space between them
  changed with it.

**New layout gives way.** A change of layout (a `:trivia` edit: the white
space and comments before a node) doesn't conflict with a change to the
code. When the other side deletes the node, or deletes or replaces a node
above it, the new layout is dropped. When the other side replaces the node
itself, the replacement takes the new layout if it kept the old one, and
otherwise keeps its own. A move of the node, or an edit inside it, keeps
the new layout. Two different new layouts for one node conflict.

**A new comment is not dropped.** Where new layout would be dropped as
above, and it holds a comment that the base didn't have there, one that
one side added or changed, the two edits conflict instead. The markers
then show the comment with its form on one side and the other side's
version on the other. A change of white space, or a comment taken out,
still gives way.

Every other edit is taken.

## Conflicts and their restarts

Each conflict signals [`merge-conflict`](conditions.md#merge-conflict).
It is not an error: with no handler, `signal` returns and the conflict is
kept. A handler can resolve it with one of four restarts:

| Restart | Takes |
| --- | --- |
| `take-ours` | Our side's edits of the conflict. |
| `take-theirs` | Their side's edits. |
| `take-base` | Neither: the base stays as it is there. |
| `take-both` | Both, ours landing first, or theirs with `(take-both :theirs)`. Only for a conflict of kind `:same-gap`. |

A conflict that is kept also leaves the base as it is there, and it is
returned.

```lisp
(handler-bind ((merge-conflict #'take-theirs))
  (merge-source *base* ours-text theirs-text))
```

When the edits taken still don't apply together, which three moves or
more can bring about, one more conflict, of kind `:whole`, holds every
edit that is not shared. It is signalled after the others, and only
`take-ours`, `take-theirs` and `take-base` resolve it.

## conflict

Structure. A conflict of a merge.

- `conflict-kind`: `:overlap` when edits of the two sides act on the same
  nodes, `:same-gap` when they only land in the same gap, and `:whole`
  when the edits that don't conflict still don't apply together.
- `conflict-ours`, `conflict-theirs`: the edits of each side that
  conflict, as they apply with the merged script.

## take-ours, take-theirs, take-base, take-both

Functions. `(take-ours &optional condition)`, and the same for
`take-theirs` and `take-base`. `(take-both &optional (first :ours) condition)`.

Each invokes the restart of its name, for `condition` when given, and
returns `nil` when no such restart is active. `take-both` signals a
[`structural-diff-type-error`](conditions.md#structural-diff-type-error)
when `first` is neither `:ours` nor `:theirs`.

## merge-scripts

Function. `(merge-scripts base ours theirs)`

Merges `ours` and `theirs`, two edit scripts or lists of edits, each made
against the tree whose root is the node `base`. Two values: the merged
edit script, which applies to `base`, and the list of the conflicts no
handler resolved. An [`edit-error`](conditions.md#edit-error) is
signalled when a script doesn't fit `base`.

```lisp
(let ((base (node-from-object '(a b c))))
  (merge-scripts base
                 (diff base (node-from-object '(a x c)))
                 (diff base (node-from-object '(a y c)))))
;; => a script that leaves (A B C) as it is, and a list of one conflict
;;    of kind :OVERLAP
```

## merge-trees

Function. `(merge-trees base ours theirs &rest keys)`

Merges the trees whose roots are the nodes `ours` and `theirs`, each made
from the tree whose root is `base`. It diffs `base` with each side, with
`keys` passed on to `diff`, and merges the two scripts with
`merge-scripts`. Two values: the merged tree, and the list of the
conflicts no handler resolved.

```lisp
(let ((base (node-from-object '(defun twice (n) (* 2 n))))
      (ours (node-from-object '(defun twice (x) (* 2 n))))
      (theirs (node-from-object '(defun twice (n) (* n 2)))))
  (object-from-node (merge-trees base ours theirs)))
;; => (DEFUN TWICE (X) (* N 2))
```

## merge-source

Function. `(merge-source base ours theirs &key (style :merge) (marker-size 7) (ours-label "ours") (base-label "base") (theirs-label "theirs"))`

Merges the sources `ours` and `theirs`, each made from the source `base`.
Each is a string or a tree that [`read-source`](source.md#read-source)
made. Three values: the merged text, the list of the conflicts no handler
resolved, and how many places in the text hold conflict markers.

Each side is diffed with `base` as [`diff-source`](source-diff.md#diff-source)
diffs it, and the two scripts are merged with `merge-scripts`, so only
what the sides changed changes. The rest of `base` is kept character for
character, comments and white space included.

A conflict that is kept is written with git's markers, each on a line of
its own, around the lines where the two sides' versions differ:

```
<<<<<<< ours
our lines
||||||| base
the base's lines
=======
their lines
>>>>>>> theirs
```

The `|||||||` part is written only when `style` is `:diff3`. `marker-size`
is the length of each marker, from 1 up, and an empty label leaves its
marker bare. Lines that both sides' versions share are written once,
outside the markers.

**Falling back to lines.** Two changes to one form that the reader kept as
opaque text, or to a form too big for the node budget, look like one
conflict to the structure, though they may touch different lines. When
both sides replace one node, and that node or a new one is opaque, or a
replace was made over the node budget, the lines of the three versions
are merged as `diff3` merges them. When that merge is clean it is taken,
and [`diff-fallback`](conditions.md#diff-fallback) is signalled with the
reason `:opaque` or `:over-budget`, from `:common-lisp` to `:lines`.
Otherwise the conflict stands.

A `structural-diff-type-error` is signalled for a `style` other than
`:merge` and `:diff3`, a `marker-size` that is not a positive integer, or
a label that is not a string.

## Limits

- The merge is only as good as the two diffs. When a diff pairs nodes
  differently from what the author meant, a move can show as a delete and
  an insert, and the merge then sees a conflict that a better pairing
  wouldn't, or misses one.
- A comment before a form belongs to that form, as in the source diff.
  When the other side rewrites the form around a new comment in several
  edits, the conflict holds only the edits that would drop the comment.
  The rest are taken, so our side of the markers can show a mix: with
  `(p (a)` and `(b))` on two lines, a comment added above `(b)`, and
  `(q)` on the other side, our side reads `(p(q)`, the comment and
  `(b))`.
- The markers are written around lines, so a conflict inside a long line
  marks the whole line, and two conflicts on one line make one marked
  place.
- Edits to the same gap conflict even when either order would do, as
  two new definitions added at the end of a file by both sides. Resolve
  such a conflict with `take-both`.

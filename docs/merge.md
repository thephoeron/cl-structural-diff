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
the new layout. Two different new layouts for one node conflict. New
layout that both sides gave a node gives way too, when the merge takes
the node away because the moves that keep it are in a conflict; each
side's version in the markers keeps it.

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

## The merge on the output targets

A merge of two texts can be shown on the same four output targets as a
diff (see [Rendering](rendering.md)): the marker tree, the text view, the
changed ranges and HTML. Each shows the diff from the base to the merged
text. Each change names the side it came from, and each conflict shows
in its place with our lines and their lines.

```lisp
(defparameter *base* (format nil "(defun area (r)~%  (* pi r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%~%(defun f (x) (+ x 1))~%"))
(defparameter *ours* (format nil "(defun perimeter (r)~%  (* 2 pi r))~%~%(defun area (r)~%  (* pi r r))~%~%(defun f (x) (+ x 2))~%"))
(defparameter *theirs* (format nil "(defun area (radius)~%  (* pi radius radius))~%~%(defun perimeter (r)~%  (* 2 pi r))~%~%(defun f (x) (+ x 3))~%"))

(render-merge *base* *ours* *theirs* :context nil)
```

Ours moved `perimeter` to the top and changed `f`. Theirs renamed `r` in
`area` and changed `f` too, which conflicts:

```
Merged as Common Lisp at level 1 (layout): 1 change from ours, 3 changes from theirs and 1 conflict.
{>1 o (defun perimeter (r)
  (* 2 pi r))>}

(defun area ([-t r-]{+t radius+})
  (* pi [-t r-]{+t radius+} [-t r-]{+t radius+}))

[<1 o (defun perimeter (r)
  (* 2 pi r))<]

[?1 kept
(defun f (x) (+ x 1))
|?1 ours
(defun f (x) (+ x 2))
|?1 theirs
(defun f (x) (+ x 3))
?1]
```

The marks are those of the [text view](rendering.md#render-source-diff),
with a letter for the side after each mark's start: `o` for ours, `t` for
theirs and `b` for an edit both sides made. A change of layout that the
view makes with no edit of its own has no letter.

A conflict is where the merge keeps the base: whole lines, the lines
that [`merge-source`](#merge-source) writes git's markers around. Where
the two sides made the same lines there, `merge-source` writes them once
with no markers, but the merge still kept the base, so the view shows a
conflict there too, with the same lines on both sides.

The merge view works on source text only, and the text view is inline
only.

## describe-merge

Function. `(describe-merge base ours theirs)`

Merges the sources `ours` and `theirs`, each made from the source `base`,
as `merge-source` merges them, and describes the merge once for all four
output targets. Each is a string or a tree that
[`read-source`](source.md#read-source) made. The result is a
`merge-description`. A
[`structural-diff-type-error`](conditions.md#structural-diff-type-error)
is signalled when a source is neither.

## merge-description

Structure. The description of a merge.

- `merge-description-diff`: the [description](rendering.md#diff-description)
  of the diff from the base to the merged text. Each of its changes names
  its side: [`change-side`](rendering.md#change) is `:ours`, `:theirs`,
  `:both`, or `nil` for a change of layout the view makes with no edit.
- `merge-description-conflicts`: the conflicts, in the order of the text,
  each a `conflict-region`.
- `merge-description-merged`: the merged text, with the base kept where
  the sides conflict.
- `merge-description-definition`, `merge-description-level`,
  `merge-description-changes`: the definition, the level and the changes
  of the diff.

## conflict-region

Structure. One conflict of a merge, as the output targets show it.

- `conflict-region-number`: its number, from 1, in the order of the text.
- `conflict-region-start`, `conflict-region-end`: where its lines are in
  the merged text, in code points.
- `conflict-region-kept`: the text of those lines, where the merge kept
  the base.
- `conflict-region-ours`, `conflict-region-theirs`: our lines and their
  lines there. A side that deleted the lines has the empty string.

## render-merge

Function. `(render-merge base ours theirs &key colour (context 3) layout stream)`

Merges as `describe-merge` does and shows the merge as text, as above:
to `stream` when it is given, returning `nil`, and as a new string
otherwise. The first line names the definition and the level, and counts
the changes from each side and the conflicts. Each conflict is shown on
lines of its own:

```
[?1 kept
the lines the merge keeps, with the marks of what was taken on them
|?1 ours
our lines
|?1 theirs
their lines
?1]
```

`colour`, `context` and `layout` are as
[`render-source-diff`](rendering.md#render-source-diff) takes them. With
`colour`, a conflict is yellow. A `structural-diff-type-error` is
signalled when an argument is of the wrong type.

## render-merge-markers

Function. `(render-merge-markers base ours theirs &key trivia)`

The marker tree of the merge, under a head that names the definition and
the level:

```lisp
(render-merge-markers *base* *ours* *theirs*)
;; => (:MERGE :DEFINITION :COMMON-LISP :LEVEL 1 :TREE
;;     ({>1o (defun perimeter (r) (* 2 pi r))}
;;      (defun area ({t r => radius}) (* pi {t r => radius} {t r => radius}))
;;      {<1o (defun perimeter (r) (* 2 pi r))}
;;      {?1 (defun f (x) (+ x 1)) |ours (defun f (x) (+ x 2)) |theirs (defun f (x) (+ x 3))}))
```

Each marker is as [`render-markers`](rendering.md#render-markers) makes
it, and [`marker-side`](rendering.md#marker) names the side. Each conflict
is a marker of kind `:conflict` in place of the top-level forms its lines
hold. Its parts are the list of those forms, as the merge keeps them,
then our text and their text. A conflict whose lines hold no form keeps
no forms. Comments and layout show only when `trivia` is true.

## merge-changes

Function. `(merge-changes base ours theirs &key layout)`

The changes and the conflicts of the merge as data: a list of property
lists in the order of the merged text. A change is as
[`source-changes`](rendering.md#source-changes) gives it, with `:target`
in the merged text, and one more property, `:side`. A conflict is

```lisp
(:kind :conflict :number 1 :base nil :target range
 :kept "(defun f (x) (+ x 1))
" :ours "(defun f (x) (+ x 2))
" :theirs "(defun f (x) (+ x 3))
")
```

with the [source range](source.md#source-ranges) of its lines in the
merged text. Changes of layout are listed only when `layout` is true. A
second value names the definition and the level, `(:definition d :level
l)`.

## render-merge-html

Function. `(render-merge-html base ours theirs &key (context 3) layout (page t) (stylesheet t) title (id-prefix "csd") stream)`

The merge as HTML: the inline view of `render-merge`, made as
[`render-html`](html.md#render-html) makes a diff, and taking the same
keys. The div has the classes `csd-diff`, `csd-merge` and `csd-inline`.
Each change has the attribute `data-side`. Each conflict is three spans,
the kept lines, ours and theirs, each starting with a link to the next.
[HTML](html.md#a-merge) lists the classes and ids.

## check-merge-targets

Function. `(check-merge-targets base ours theirs &key layout (markers #'render-merge-markers) (text #'render-merge) (ranges #'merge-changes) (html #'render-merge-html))`

Checks that the four output targets show the merge as `describe-merge`
describes it: each names the definition and the level, shows each change
as its kind with its side, and shows each conflict with its number, our
lines and their lines; and the marker tree and the ranges show no more
conflicts than there are. The targets are made by the functions given,
which take the arguments of the functions they default to. The result is
a list of what failed, each a property list `(:target target :change n
:conflict n :problem problem)` with the problem `:head`, `:missing` or
`:extra`, or `nil` when nothing failed.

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

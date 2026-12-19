# The source diff

Package `cl-structural-diff/source-diff`. The top-level package
`cl-structural-diff` exports the same symbols.

The source diff compares two texts of Common Lisp source. It reads both
with the [source front end](source.md), diffs the two trees with
[`diff`](edits.md#diff), and shows the result on the text: inline or side
by side, with or without ANSI colour, as HTML, or as a list of changed
ranges for editors. It can also apply the script to the old text, changing
only what the edits touch. The views are on the
[rendering](rendering.md) and [HTML](html.md) pages.

```lisp
(defparameter *old* (format nil "(in-package #:shapes)~%~%(defun area (r)~%  ;; Area of a circle.~%  (* pi r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%"))
(defparameter *new* (format nil "(in-package #:shapes)~%~%(defun perimeter (r)~%  (* 2 pi r))~%~%(defun area (r)~%  ;; The area of a circle.~%  (* pi (expt r 2)))~%"))
(defparameter *script* (diff-source *old* *new*))

(mapcar #'edit-kind (script-edits *script*))
;; => (:MOVE :TRIVIA :INSERT :DELETE :MOVE)
(string= (patch-source *old* *script*) *new*)    ; => T
(render-source-diff *old* *script* :context nil)
```

The last form gives this text: a line that names the definition and the
level and counts the changes, and then the old text with each change
marked where it is:

```
Compared as Common Lisp at level 1 (layout): 1 insertion, 1 deletion, 2 moves and 1 changed comment.
(in-package #:shapes)

{>1 (defun perimeter (r)
  (* 2 pi r))>}

(defun area (r)
  [-;; Area of a circle.-]{+;; The area of a circle.+}
  (* pi {+(expt {>2 r>} 2)+} [<2 r<] [-r-]))

[<1 (defun perimeter (r)
  (* 2 pi r))<]
```

`perimeter` is move 1: `{>1 ... >}` is where it lands and `[<1 ... <]`
where it leaves. The comment of `area` changed. In `(* pi r r)`, the
first `r` is move 2 into the new `(expt r 2)`, and the second is deleted.

## What is a change

- **Top-level forms are paired by key first.** A definition keeps its
  identity when it moves or when what is around it changes, so moving a
  function is a move, not a delete and an insert. See `top-level-key`.
- **Code** changes as the edit script says: inserts, deletes, replaces and
  moves. A wrap, a new form put around forms that stay where they are,
  shows as one change, with the new form's parentheses marked, and so does
  an unwrap, a form taken away with its children left in its place. When
  that can't be shown in place, it is an insert or a delete and moves.
- **Comments** that change are a change of their own, shown as deleted and
  inserted text. A changed comment is not a change to the tree, so it
  never makes a form count as replaced.
- **White space** that changes, and nothing else, is a change of layout.
  It shows only when `layout` is true. Otherwise the new layout is shown,
  unmarked, and the old is left out.
- **Marks hug what they mark.** The white space before a form that is
  inserted, deleted, replaced or moved stays outside its mark, as layout,
  and so does the white space around a changed comment. The white space
  before a deleted form, or before where a form moves from, still shows,
  unmarked, so that `(* 2 n)` becomes `(* {+n+} 2 [-n-])` and not
  `(* {+n+} 2[-n-])`. A mark holds white space only inside what it marks,
  such as between a comment and the form after it, or, when `layout` is
  true, white space that came or went, which is then marked with the mark
  next to it.

With `layout` true, every character of both texts is somewhere in the
view: text that stays is shown once, and the rest is marked with the side
it belongs to. Without it, taking the marks out gives the new text but for
white space.

## diff-source

Function. `(diff-source base target &rest keys)`

The edit script that makes the source `base` into the source `target`,
each a string or a tree that [`read-source`](source.md#read-source) made.
It is `diff` with the definition `:common-lisp`, with the top-level forms
paired first by `top-level-key`, and with `:trivia` edits, so that
`patch-source` gives the target text exactly. `keys` go to `diff` and come
first, so they can change `min-size`, `threshold`, `budget` and the rest.

It returns three values: the script, and the trees of `base` and `target`.

An error of type `structural-diff-type-error` is signalled when `base` or
`target` is neither a string nor a tree of kind `:source`. What `diff`
signals, it signals too.

## patch-source

Function. `(patch-source base script)`

The text that `script`, an edit script or a list of edits, makes of the
source `base`, a string or a tree `read-source` made. The script must be
against that base, as `diff-source` makes it.

Only what the edits touch changes: the rest of `base` is kept character
for character, comments and white space included. For the whole script
`diff-source` makes of two texts, the result is the second text exactly.

A part of a script works too. Where two neighbours would then run together
as one token, such as `a` and `b` in `ab`, a space goes between them. The
tests check on random texts that the result then reads back as the tree
`apply-edits` makes. They leave out trees with opaque text or dotted
lists, and trees no text stands for, which a part can make: `#C` with one
number, for example. For those the text is written all the same.

An error of type `edit-error` is signalled when the edits don't fit
`base`, as by [`apply-edits`](edits.md#apply-edits).

## Showing the diff

The functions that show a source diff moved to the rendering package in
version 0.0.8, so that every output target is made from one description
of the diff. The top-level package still exports them all.

- [`render-source-diff`](rendering.md#render-source-diff): the text view,
  inline or side by side.
- [`source-changes`](rendering.md#source-changes): the changed ranges.
- [`render-html`](html.md#render-html): HTML with CSS.
- [`render-markers`](rendering.md#render-markers): the marker tree.

## top-level-key

Function. `(top-level-key node)`

The key of `node`, a top-level form of a tree `read-source` made, or `nil`
when it has none. `diff-source` pairs forms with the same key before
anything else, the first with the first when a key comes more than once.

- A list whose operator's name starts with `DEF`, such as `defun`,
  `defclass`, `define-condition` or `defsystem`, and whose second element
  is a symbol or a list, is keyed by its operator and that name.
- A `defmethod` is keyed by its qualifiers and the specializers of its
  required parameters as well, as CLHS 7.6.3 tells methods apart. A
  parameter with no specializer counts as `T`.
- `in-package` is keyed by its argument.
- Each `#+` or `#-` around the form comes first, with its feature
  expression, so the same definition under another guard is another form.

Symbols are folded as the standard reader folds them with readtable case
`:upcase`, so `foo`, `Foo` and `FOO` are one name, while `|foo|` and
`f\oo` are others. The operator loses its package prefix; the name keeps
its own. Comments and white
space are left out.

```lisp
(top-level-key (aref (node-children (read-source "(defmethod area :around ((s circle) &key precise) s)")) 0))
;; => ("DEFMETHOD" "AREA" (":AROUND") ("CIRCLE"))
(top-level-key (aref (node-children (read-source "#+sbcl (DEFUN cl-user::Foo ())")) 0))
;; => (("#+" "SBCL") "DEFUN" "CL-USER::FOO")
(top-level-key (aref (node-children (read-source "(print 1)")) 0))
;; => NIL
```

An error of type `structural-diff-type-error` is signalled when `node` is
not a node.

## Limits

- The view is of tokens, not lines: a change starts where its first token
  or comment starts, so a form inserted on a line of its own is marked on
  that line, with the line end before it outside the mark.
- The white space before a form that is deleted, moved away or unwrapped
  still shows, unmarked, and so does the white space the target has in its
  place, so the view can show two spaces where the new text has one, as in
  `(list x [&(&] a b[&)&] y)`. With `layout` true, each is marked with its
  side.
- Side by side, the two columns line up only at line ends that both texts
  have, so a block of changed lines shows its old lines on the left and
  its new lines on the right, one after the other.
- Keys are only for top-level forms. Inside a form, children are matched
  by content.
- Symbols are folded for `:upcase` only, whatever readtable the text was
  written for.

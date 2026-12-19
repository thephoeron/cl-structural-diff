# The source diff

Package `cl-structural-diff/source-diff`. The top-level package
`cl-structural-diff` exports the same symbols.

The source diff compares two texts of Common Lisp source. It reads both
with the [source front end](source.md), diffs the two trees with
[`diff`](edits.md#diff), and shows the result on the text: inline or side
by side, with or without ANSI colour, or as a list of changed ranges for
editors. It can also apply the script to the old text, changing only what
the edits touch.

```lisp
(defparameter *old* (format nil "(in-package #:shapes)~%~%(defun area (r)~%  ;; Area of a circle.~%  (* pi r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%"))
(defparameter *new* (format nil "(in-package #:shapes)~%~%(defun perimeter (r)~%  (* 2 pi r))~%~%(defun area (r)~%  ;; The area of a circle.~%  (* pi (expt r 2)))~%"))
(defparameter *script* (diff-source *old* *new*))

(mapcar #'edit-kind (script-edits *script*))
;; => (:MOVE :TRIVIA :INSERT :DELETE :MOVE)
(string= (patch-source *old* *script*) *new*)    ; => T
(render-source-diff *old* *script* :context nil)
```

The last form gives this text, the old text with each change marked where
it is:

```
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
  moves. A wrap shows as the insert of the new form and moves into it, and
  an unwrap as a delete and moves out of it.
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

## render-source-diff

Function. `(render-source-diff base script &key (style :inline) colour (context 3) layout (width 160) stream)`

Shows `script`, an edit script or a list of edits, on the source `base`,
as text. With `stream`, it writes to it and returns `nil`; without, it
returns the text as a string.

- `style` `:inline` shows the old text with each change where it is.
  `:side-by-side` shows the old text on the left and the new on the
  right, in two columns that together take `width` characters, lined up
  where the two have the same lines.
- `context` is the number of lines shown around each change, in hunks
  headed `@@ -line,count +line,count @@` as `diff -u` heads them. Hunks
  whose context would touch are one, and a side with no lines in a hunk
  is at line 0. With `context` `nil`, the whole text is shown with no
  header. Side by side, a header gives only the two lines it starts at.
- `colour`, when true, uses ANSI colours instead of brackets.
- `layout`, when true, marks changes of white space too.

| Change | Plain | Colour |
| --- | --- | --- |
| deleted text | `[-x-]` | red |
| inserted text | `{+x+}` | green |
| where move 1 takes text from | `[<1 x<]` | cyan, starting with `<1>` |
| where move 1 lands | `{>1 x>}` | cyan, starting with `<1>` |

Moves are numbered from 1 in the order of the script. A replace shows as
the old text deleted and the new inserted, and so does a changed comment.
A mark starts and ends with what it marks, not with white space (see
[What is a change](#what-is-a-change)).
Colour stops at the end of each line, so a pager shows each line on its
own. Side by side, tabs become spaces to the next multiple of 8, and long
lines wrap within their column.

The plain marks can't always be taken apart again: a deleted `[` or an
inserted `{` just before the mark that ends it reads as the start of a
mark. Use the colours, or `source-changes`, when that matters.

An error of type `edit-error` is signalled when the edits don't fit
`base`, and one of type `structural-diff-type-error` when `style` is
neither `:inline` nor `:side-by-side`, `context` is neither `nil` nor a
non-negative integer, or `width` is less than 5.

Side by side, the example above, with a width of 64:

```
(in-package #:shapes)          | (in-package #:shapes)         
                               |                               
                               | {>1 (defun perimeter (r)>}    
                               | {>1   (* 2 pi r))>}           
                               |                               
(defun area (r)                | (defun area (r)               
  [-;; Area of a circle.-]     |   {+;; The area of a circle.+}
  (* pi [<2 r<] [-r-]))        |   (* pi {+(expt {>2 r>} 2)+}))
                               |                               
[<1 (defun perimeter (r)<]     |                               
[<1   (* 2 pi r))<]            |                               
```

## source-changes

Function. `(source-changes base script &key layout)`

The changes `script` makes to the source `base`, as a list of property
lists in the order they come in the text:

```lisp
(:kind kind :base range :target range :move number)
```

- The kind is `:delete`, `:insert`, `:replace`, `:move`, `:comment` for
  trivia whose comments changed, or `:layout` for white space that
  changed, which is listed only when `layout` is true: trivia that
  changed in white space only, and the white space the text view keeps
  outside a mark.
- The ranges are [source ranges](source.md#source-ranges): six integers,
  the start and end offsets in code points, then the line from 1 and the
  column from 0 of each. `:base` is in the text of `base`, and `:target`
  in the text `patch-source` gives. A side the change has no text on is
  `nil`.
- A delete gives one entry for each stretch of text it takes away, and an
  insert one for each it adds, so what moves out of a deleted form, or
  into an inserted one, is not part of them. A move's ranges hold
  whatever changed inside it. As in the text view, a range starts and ends
  with what changed: the white space before a form, and around a changed
  comment, is layout.
- `number` numbers the moves from 1, in the order of the script, as the
  text view numbers them. It is `nil` for the other kinds.

```lisp
(source-changes *old* *script*)
;; => ((:KIND :MOVE :BASE (77 111 7 0 8 13) :TARGET (23 57 3 0 4 13) :MOVE 1)
;;     (:KIND :COMMENT :BASE (41 61 4 2 4 22) :TARGET (77 101 7 2 7 26) :MOVE NIL)
;;     (:KIND :INSERT :BASE NIL :TARGET (110 115 8 8 8 13) :MOVE NIL)
;;     (:KIND :INSERT :BASE NIL :TARGET (117 120 8 15 8 18) :MOVE NIL)
;;     (:KIND :MOVE :BASE (70 71 5 8 5 9) :TARGET (116 117 8 14 8 15) :MOVE 2)
;;     (:KIND :DELETE :BASE (72 73 5 10 5 11) :TARGET NIL :MOVE NIL))
```

An error of type `edit-error` is signalled when the edits don't fit
`base`, and one of type `structural-diff-type-error` when `base` is
neither a string nor a tree of source.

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

- A wrap or an unwrap shows as an insert or a delete and numbered moves.
  Showing it as one change is part of milestone 8 of
  [BUILD-PLAN.md](../BUILD-PLAN.md).
- The view is of tokens, not lines: a change starts where its first token
  or comment starts, so a form inserted on a line of its own is marked on
  that line, with the line end before it outside the mark.
- Side by side, the two columns line up only at line ends that both texts
  have, so a block of changed lines shows its old lines on the left and
  its new lines on the right, one after the other.
- Keys are only for top-level forms. Inside a form, children are matched
  by content.
- Symbols are folded for `:upcase` only, whatever readtable the text was
  written for.

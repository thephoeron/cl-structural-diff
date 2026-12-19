# Rendering

Package `cl-structural-diff/rendering`. The top-level package
`cl-structural-diff` exports the same symbols.

A diff can be shown on four output targets:

- the **marker tree**, one Lisp object for the REPL and for tests;
- the **text view**, inline or side by side, plain or in ANSI colour,
  which is also what the [git command](git.md) prints;
- the **changed ranges**, a list of data for editors;
- **HTML** with CSS, on [its own page](html.md).

All four are made from one **description** of the diff, which
`describe-diff` makes. Each target names the definition and the semantic
level the diff was made with, and shows every change the description
holds, as its kind. `check-output-targets` checks that they do.

At level 1, the only level so far, white space is set aside: two trees
that differ only in layout are equal. A change of layout is still in the
description, but a target shows it only when asked to, and never as a
change to the code. A changed comment is shown as a change of its own.

## describe-diff

Function. `(describe-diff base script)`

The description of `script`, an edit script or a list of edits, on the
tree it was made against, `base`: a node, or for source a string. Every
output target is made from it.

An error of type `edit-error` is signalled when the edits don't fit
`base`, as by [`apply-edits`](edits.md#apply-edits), and one of type
`structural-diff-type-error` when `base` is neither a node nor a string.

```lisp
(defparameter *old* (format nil "(in-package #:shapes)~%~%(defun area (r)~%  ;; Area of a circle.~%  (* pi r r))~%~%(defun perimeter (r)~%  (* 2 pi r))~%"))
(defparameter *new* (format nil "(in-package #:shapes)~%~%(defun perimeter (r)~%  (* 2 pi r))~%~%(defun area (r)~%  ;; The area of a circle.~%  (* pi (expt r 2)))~%"))
(defparameter *script* (diff-source *old* *new*))
(defparameter *description* (describe-diff *old* *script*))

(list (description-definition *description*) (description-level *description*))
;; => (:COMMON-LISP 1)
(mapcar #'change-kind (description-changes *description*))
;; => (:LAYOUT :MOVE :COMMENT :LAYOUT :INSERT :LAYOUT :MOVE :LAYOUT :LAYOUT :DELETE :LAYOUT)
```

### diff-description

Structure. Read it with:

- `description-definition`: the definition the diff was made with, such
  as `:common-lisp`, or `nil`.
- `description-level`: the semantic level, `1`.
- `description-changes`: the changes, numbered from 1 in reading order:
  in the order of the text for source, and in the order of the script for
  any other tree.
- `description-parts`: for source, the text of both sides in order, as
  parts; for any other tree, `nil`.

When the script has no edits, the definition is `:common-lisp` for source
and `nil` for any other tree, and the level is 1.

### change

Structure. One change of a description. Read it with:

- `change-number`: its number, from 1.
- `change-kind`: what it does, one of the kinds below.
- `change-level`: the semantic level it was found at.
- `change-group`: `(:move n)`, `(:wrap n)` or `(:unwrap n)`, numbered
  from 1 for each kind, or `nil`.
- `change-record`: the provenance of its edit (see
  [edits](edits.md)), which says the definition, the level and whether
  the diff fell back to a simpler one.
- `change-base` and `change-target`: where it is on each side. For source,
  a list of [source ranges](source.md#source-ranges); for any other tree,
  the path of its edit in the base and its place in the target.
- `change-edits`: the edits it stands for.
- `change-side`: in the description of a merge, the side it came from,
  `:ours`, `:theirs` or `:both`, or `nil` (see
  [three-way merge](merge.md#merge-description)); always `nil` in the
  description of a diff.

| Kind | What changed |
| --- | --- |
| `:insert` | A node was put in. |
| `:delete` | A node was taken out. |
| `:replace` | A node was put in place of another. |
| `:move` | A node moved. |
| `:wrap` | A new node was put around nodes that stay where they are. |
| `:unwrap` | A node was taken away and its children left where it was. |
| `:comment` | The comments around a node changed. |
| `:layout` | Only white space changed. |

A wrap and an unwrap are one change each, with their moves in it. When
the nodes of a wrap don't sit together where it lands, or something else
lands among the children of an unwrap, or something that stays is
between them, it can't be shown as one change. It is then an insert or a
delete and moves, on every target.

### part

Structure. A piece of the text of a description of source. Read it with:

- `part-text`: the text.
- `part-marks`: the marks it is shown in, innermost first, each a pair
  `(mark . change)`. The marks are `:insert`, `:delete`, `:move-from`,
  `:move-to`, `:wrap`, `:unwrap`, and for white space `:layout-old`,
  `:layout-new` and `:space-old`.
- `part-change`: the change it is part of, or `nil`.
- `part-base-start` and `part-target-start`: where it starts in each text,
  in code points, or `nil` on a side it is not in.

Taking the text of every part with a base start gives the base text, and
taking every part with a target start gives the target text.

## render-markers

Function. `(render-markers base script &key trivia)`

The marker tree of `script`, an edit script or a list of edits, on the
tree `base`, a node or for source a string: the base and the target
merged into one Lisp object, with a marker wherever something changed,
under a head that names the definition and the level:

```lisp
(:diff :definition definition :level level :tree tree)
```

- Where nothing changed, the tree is the object the base stands for.
- Each change is a `marker` in its place.
- The moves are numbered as the text view numbers them.

For a tree of the [in-memory front end](in-memory.md), the tree is made
as `object-from-node` makes it:

```lisp
(flet ((show (a b)
         (render-markers (node-from-object a)
                         (diff (node-from-object a) (node-from-object b)))))
  (list (show '(defun twice (n) (* 2 n)) '(defun twice (n) (* n 2)))
        (show '(a b c) '(a x c))
        (show '((x y) a (p q)) '((p q) a (x y)))
        (show '(x a b y) '(x (a b) y))
        (show '(a (b c) d) '(a b c d))
        (show #(1 2 3) #(1 3))))
;; => ((:DIFF :DEFINITION NIL :LEVEL 1 :TREE (DEFUN TWICE (N) (* {+ N} 2 {- N})))
;;     (:DIFF :DEFINITION NIL :LEVEL 1 :TREE (A {B => X} C))
;;     (:DIFF :DEFINITION NIL :LEVEL 1 :TREE ({>1 (P Q)} {>2 A} (X Y) {<2 A} {<1 (P Q)}))
;;     (:DIFF :DEFINITION NIL :LEVEL 1 :TREE (X {wrap (A B)} Y))
;;     (:DIFF :DEFINITION NIL :LEVEL 1 :TREE (A {unwrap (B C)} D))
;;     (:DIFF :DEFINITION NIL :LEVEL 1 :TREE #(1 {- 2} 3)))
```

For source, the tree holds the tokens and forms as written, and interns
no symbol: a token is a `source-token` and a form a list can't show, such
as a vector, `'x` or `#+sbcl x`, is a `source-form`. Both print as the text
they stand for. The top-level forms are a list.

```lisp
(render-markers *old* *script*)
;; => (:DIFF :DEFINITION :COMMON-LISP :LEVEL 1 :TREE
;;     ((in-package #:shapes) {>1 (defun perimeter (r) (* 2 pi r))}
;;      (defun area (r) (* pi {+ (expt {>2 r} 2)} {<2 r} {- r}))
;;      {<1 (defun perimeter (r) (* 2 pi r))}))
```

Changes of comments and of layout show only when `trivia` is true. A
changed comment shows where it is, as `{comment old => new}`, and a node
whose white space alone changed as `{layout x}`. A change at the end of a
list, before its closing parenthesis, is a marker of its own there. A
moved node's comments go with it, and the comments that open a file come
first among its top-level forms.

```lisp
(render-markers *old* *script* :trivia t)
;; => (:DIFF :DEFINITION :COMMON-LISP :LEVEL 1 :TREE
;;     ((in-package #:shapes) {>1 (defun perimeter (r) (* 2 pi r))}
;;      (defun area (r)
;;       {comment ";; Area of a circle." => ";; The area of a circle."}
;;       (* pi {+ (expt {>2 r} 2)} {<2 r} {- r}))
;;      {<1 (defun perimeter (r) (* 2 pi r))}))
(render-markers "(a  b)" (diff-source "(a  b)" "(a b)") :trivia t)
;; => (:DIFF :DEFINITION :COMMON-LISP :LEVEL 1 :TREE ((a {layout b})))
```

The head is a list that starts with `:diff`, so the tree is
`(getf (rest marker-tree) :tree)`.

An error of type `edit-error` is signalled when the edits don't fit
`base`, as by `apply-edits`, and one of type `structural-diff-type-error`
when `base` is neither a node nor a string, or a node is of a kind the
in-memory front end does not make.

### marker

Structure. A change in a marker tree. Read it with `marker-kind`,
`marker-number`, `marker-parts` and `marker-side`. A marker prints as
shown here. When `*print-readably*` is true it prints as a structure,
`#S(...)`, which reads back as a marker with the same kind, number and parts.

| Kind | Prints as | Parts | Meaning |
| --- | --- | --- | --- |
| `:insert` | `{+ x}` | `(x)` | `x` is inserted here. |
| `:delete` | `{- x}` | `(x)` | `x` is deleted. |
| `:replace` | `{x => y}` | `(x y)` | `x` is replaced by `y`. |
| `:move-from` | `{<1 x}` | `(x)` | `x` moves away from here, as move 1. |
| `:move-to` | `{>1 x}` | `(x)` | Move 1 lands here, as `x`. |
| `:wrap` | `{wrap x}` | `(x)` | `x` is a new node put around nodes that were here. |
| `:unwrap` | `{unwrap x}` | `(x)` | `x` is a node taken away, its children left in its place. |
| `:comment` | `{comment "a" => "b"}` | `("a" "b")` | The comments `a` became `b`, one to a line. |
| `:layout` | `{layout x}` or `{layout}` | `(x)` or `()` | Only the white space of `x`, or at the end of a list, changed. |
| `:instance` | `{instance C p ...}` | `(C p ...)` | An instance of class `C`, with parts `p ...`. |

`marker-number` is the number of a move or a conflict, and `nil` for any
other marker. `marker-side` is the side a marker of a merge came from,
`:ours`, `:theirs` or `:both`, and `nil` in a diff. A marker of a merge
prints its side as a letter after its sign, `o`, `t` or `b`: `{+t x}`,
`{<1o x}`, `{b x => y}`. A merge has one more kind of marker, `:conflict`,
which prints as `{?1 x |ours a |theirs b}`: conflict 1, where the merge
keeps the forms `x`, and the sides have the texts `a` and `b`. Its parts
are `((x) "a" "b")`. See
[render-merge-markers](merge.md#render-merge-markers).

The moves of a wrap or an unwrap shown as one change are not marked. A
wrap shows the nodes it takes in inside it, where they end up, and an
unwrap shows them inside it, where they were. An instance is always shown
as a marker, because it can't be made from its parts without knowing its
class.

### source-token and source-form

Structures. A `source-token` is a token, a string, a character or opaque
text of source; read its text with `source-token-text`. A `source-form` is
a form of source that a list can't show; read it with
`source-form-prefix`, `source-form-parts` and `source-form-suffix`. It
prints as its prefix, its parts with a space between each two, and its
suffix. A dotted list is a `source-form` with a `.` among its parts.

```lisp
(render-markers "(list 'a #(1 2) #+sbcl \"s\" (a . b) #\\x)"
                (diff-source "(list 'a #(1 2) #+sbcl \"s\" (a . b) #\\x)"
                             "(list 'a #(1 3) #+sbcl \"s\" (a . c) #\\x)"))
;; => (:DIFF :DEFINITION :COMMON-LISP :LEVEL 1 :TREE
;;     ((list 'a #(1 {2 => 3}) #+sbcl "s" (a . {b => c}) #\x)))
```

When `*print-readably*` is true, both print as structures, `#S(...)`,
which read back with the same text.

## render-source-diff

Function. `(render-source-diff base script &key (style :inline) colour (context 3) layout (width 160) stream)`

Shows `script`, an edit script or a list of edits, on the source `base`,
a string or a tree [`read-source`](source.md#read-source) made, as text.
With `stream`, it writes to it and returns `nil`; without, it returns the
text as a string.

The first line names the definition and the level and counts the
changes, those of layout only when `layout` is true. Then:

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
| the own text of a node a wrap puts around others | `{&x&}` | magenta |
| the own text of a node an unwrap takes away | `[&x&]` | magenta |

```lisp
(render-source-diff *old* *script* :context nil)
```

gives this text:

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

A wrap marks the parentheses of the new form and leaves what it takes in
unmarked, and an unwrap marks the parentheses of the form it takes away:

```
Compared as Common Lisp at level 1 (layout): 1 wrap.
(list x {&(&}a b{&)&} y)
```

```
Compared as Common Lisp at level 1 (layout): 1 unwrap.
(list x [&(&] a b[&)&] y)
```

Moves are numbered from 1 in the order of the script. A replace shows as
the old text deleted and the new inserted, and so does a changed comment.
A mark starts and ends with what it marks, not with white space (see
[the source diff](source-diff.md#what-is-a-change)). Colour stops at the
end of each line, so a pager shows each line on its own. Side by side,
tabs become spaces to the next multiple of 8, and long lines wrap within
their column.

The plain marks can't always be taken apart again: a deleted `[` or an
inserted `{` just before the mark that ends it reads as the start of a
mark. Use the colours, HTML or `source-changes` when that matters.

An error of type `edit-error` is signalled when the edits don't fit
`base`, and one of type `structural-diff-type-error` when `base` is not
source, `style` is neither `:inline` nor `:side-by-side`, `context` is
neither `nil` nor a non-negative integer, or `width` is less than 5.

Side by side, the example above, with a width of 64:

```
Compared as Common Lisp at level 1 (layout): 1 insertion, 1 deletion, 2 moves and 1 changed comment.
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
(:kind kind :base range :target range :group group :level level :record record)
```

- The kind is one of the kinds of a [change](#change). `:layout` is
  listed only when `layout` is true.
- The ranges are [source ranges](source.md#source-ranges): six integers,
  the start and end offsets in code points, then the line from 1 and the
  column from 0 of each. `:base` is in the text of `base`, and `:target`
  in the text `patch-source` gives. A side the change has no text on is
  `nil`.
- A delete gives one entry for each stretch of text it takes away, and an
  insert one for each it adds, so what moves out of a deleted form, or
  into an inserted one, is not part of them. A move's ranges hold
  whatever changed inside it. A wrap's base range holds what it takes in,
  and an unwrap's target range what it lets go. As in the text view, a
  range starts and ends with what changed.
- The group is `(:move n)`, `(:wrap n)` or `(:unwrap n)`, numbered as the
  text view numbers them, or `nil`. It replaces the `:move` of version
  0.0.7.
- The level is the semantic level, and the record the provenance of the
  edit.

A second value names the definition and the level:
`(:definition definition :level level)`.

```lisp
(mapcar (lambda (entry)
          (list (getf entry :kind) (getf entry :base) (getf entry :target) (getf entry :group)))
        (source-changes *old* *script*))
;; => ((:MOVE (77 111 7 0 8 13) (23 57 3 0 4 13) (:MOVE 1))
;;     (:COMMENT (41 61 4 2 4 22) (77 101 7 2 7 26) NIL)
;;     (:INSERT NIL (110 115 8 8 8 13) NIL)
;;     (:INSERT NIL (117 120 8 15 8 18) NIL)
;;     (:MOVE (70 71 5 8 5 9) (116 117 8 14 8 15) (:MOVE 2))
;;     (:DELETE (72 73 5 10 5 11) NIL NIL))
(nth-value 1 (source-changes *old* *script*))
;; => (:DEFINITION :COMMON-LISP :LEVEL 1)
```

An error of type `edit-error` is signalled when the edits don't fit
`base`, and one of type `structural-diff-type-error` when `base` is
neither a string nor a tree of source.

## check-output-targets

Function. `(check-output-targets base script &key layout (markers #'render-markers) (text #'render-source-diff) (ranges #'source-changes) (html #'render-html))`

Checks that every output target shows `script` on the source `base` as
its description says:

- the marker tree, the text view, the ranges and the HTML each name the
  definition and the level;
- each change shows on each of them as its kind, and a change of layout
  only when `layout` is true;
- without `layout`, a diff whose changes are all of layout shows no
  change on any of them.

It returns a list of what failed, each a property list
`(:target target :change number :problem problem)`, or `nil` when nothing
did. The target is `:marker-tree`, `:text`, `:ranges` or `:html`. The
problem is `:head` (the definition or the level is not named), `:missing`
(the change is not shown as its kind), `:extra` (HTML shows a change the
description doesn't hold) or `:layout-shown`.

The targets are made by `markers`, `text`, `ranges` and `html`, which take
the arguments `render-markers`, `render-source-diff`, `source-changes`
and `render-html` take. A renderer for a later level or a later syntax can
be checked the same way, with no test library.

```lisp
(check-output-targets *old* *script*)              ; => NIL
(check-output-targets *old* *script* :layout t)    ; => NIL
```

An error of type `edit-error` is signalled when the edits don't fit
`base`, and one of type `structural-diff-type-error` when `base` is not
source.

# Rendering

Package `cl-structural-diff/rendering`. The top-level package
`cl-structural-diff` exports the same symbols.

`render-markers` shows an edit script on the tree it was made against, as
one Lisp object: the base and the target merged, with a marker wherever
something changed. It is meant for the REPL and for tests. Milestone 8
moves it onto one description of a diff shared by every output target.

```lisp
(let ((old (node-from-object '(defun twice (n) (* 2 n))))
      (new (node-from-object '(defun twice (n) (* n 2)))))
  (render-markers old (diff old new)))
;; => (DEFUN TWICE (N) (* {+ N} 2 {- N}))
```

## render-markers

Function. `(render-markers base script)`

The marker tree of `script`, an edit script or a list of edits, on the tree
whose root is the node `base`.

- Where nothing changed, the tree is the object the base stands for, made
  as `object-from-node` makes it.
- Each change is a `marker` in its place.
- The moves are numbered in the order of the script, from 1.

The tree must be one the [in-memory front end](in-memory.md) makes, so
that it can be turned back into objects. An error of type `edit-error` is
signalled when the edits don't fit `base`, as by `apply-edits`, and one of
type `structural-diff-type-error` when a node is of a kind the in-memory
front end does not make.

## marker

Structure. A change in a marker tree. Read it with `marker-kind`,
`marker-number` and `marker-parts`. A marker prints as shown here. When
`*print-readably*` is true it prints as a structure, `#S(...)`, which reads
back as a marker with the same kind, number and parts.

| Kind | Prints as | Parts | Meaning |
| --- | --- | --- | --- |
| `:insert` | `{+ x}` | `(x)` | `x` is inserted here. |
| `:delete` | `{- x}` | `(x)` | `x` is deleted. |
| `:replace` | `{x => y}` | `(x y)` | `x` is replaced by `y`. |
| `:move-from` | `{<1 x}` | `(x)` | `x` moves away from here, as move 1. |
| `:move-to` | `{>1 x}` | `(x)` | Move 1 lands here, as `x`. |
| `:wrap` | `{wrap x}` | `(x)` | `x` is a new node put around nodes that were here. |
| `:unwrap` | `{unwrap x}` | `(x)` | `x` is a node taken away, its children left in its place. |
| `:instance` | `{instance C p ...}` | `(C p ...)` | An instance of class `C`, with parts `p ...`. |

`marker-number` is the number of a move, and `nil` for any other marker.

The moves of a wrap or an unwrap are not marked. A wrap shows the nodes it
takes in inside it, where they end up, and an unwrap shows them inside it,
where they were. An instance is always shown as a marker, because it can't
be made from its parts without knowing its class.

```lisp
(flet ((show (a b)
         (render-markers (node-from-object a)
                         (diff (node-from-object a) (node-from-object b)))))
  (list (show '(a b c) '(a x c))
        (show '((x y) a (p q)) '((p q) a (x y)))
        (show '(x a b y) '(x (a b) y))
        (show '(a (b c) d) '(a b c d))
        (show #(1 2 3) #(1 3))))
;; => ((A {B => X} C)
;;     ({>1 (P Q)} {>2 A} (X Y) {<2 A} {<1 (P Q)})
;;     (X {wrap (A B)} Y)
;;     (A {unwrap (B C)} D)
;;     #(1 {- 2} 3))
```

# Conditions

Package `cl-structural-diff/conditions`. The top-level package
`cl-structural-diff` exports the same symbols.

Every condition the library signals is a `structural-diff-condition`, so a
handler for that one type sees all of them.

```
structural-diff-condition
  structural-diff-error            (also an ERROR)
    structural-diff-type-error     (also a TYPE-ERROR)
    circular-structure-error
    edit-error
    source-encoding-error
  diff-fallback                    (not an error, not a warning)
  merge-conflict                   (not an error, not a warning)
```

## structural-diff-condition

Condition type. The root of the hierarchy. It is a `condition` and not an
`error`.

## structural-diff-error

Condition type, under `structural-diff-condition` and `error`. The root of
the library's errors: the call can't go on as asked.

## structural-diff-type-error

Condition type, under `structural-diff-error` and `type-error`. An
argument to a function of the library is not of the type the function
needs. Because it is a `type-error` too, `type-error-datum` gives the
argument and `type-error-expected-type` the type it should have had, and a
handler for `type-error` sees it. It has no reader of its own.

[`make-node`](nodes.md#make-node) signals it when the kind is not a symbol
and when a child is not a node. [`diff`](edits.md#diff),
[`apply-edits`](edits.md#apply-edits) and the other operations on edit
scripts signal it when an argument is of the wrong type, and
[`level-equal-p`](matching.md#level-equal-p) when a level has no method.
The [source front end](source.md) signals it when a text is not a string,
when a tree to write back holds what isn't source, and when a source range
is not one.

```lisp
(handler-case (cl-structural-diff:make-node :call :children '(1))
  (cl-structural-diff:structural-diff-type-error (condition)
    (list (type-error-datum condition)
          (type-error-expected-type condition))))
;; => (1 CL-STRUCTURAL-DIFF/NODES:NODE)
```

Arguments are checked where a wrong one would otherwise turn up later as
a puzzle, not everywhere. Other wrong arguments, such as a label test that
is not a function, are errors of whatever type the implementation signals.

## circular-structure-error

Condition type, under `structural-diff-error`. An object that was to be
made into a tree contains itself. A tree can't hold a circular structure,
so it is out of scope. An object that is only shared, reached twice and
never from inside itself, is not an error.

| Initarg | Reader | Meaning |
| --- | --- | --- |
| `:object` | `circular-structure-error-object` | The cons, vector or opened object that was reached again from inside itself. `nil` by default. |

The report reads `The object contains itself, and a circular structure
can't be made into a tree.` It does not print the object, because printing
a circular object does not end unless `*print-circle*` is true.

[`node-from-object`](in-memory.md#circular-and-shared-structure) signals
it.

## edit-error

Condition type, under `structural-diff-error`. An edit script doesn't fit
the tree it is applied to, or a printed edit script is malformed.

| Initarg | Reader | Meaning |
| --- | --- | --- |
| `:edit` | `edit-error-edit` | The edit that doesn't fit, or the part of a printed script that is malformed. `nil` by default. |
| `:reason` | `edit-error-reason` | Why, as a keyword. `nil` by default. |

The reasons are listed under [`apply-edits`](edits.md#apply-edits).
`sexp-to-script` signals it with the reason `:malformed`. The report reads
`An edit doesn't fit the tree or is malformed: <reason>.` It leaves the
edit out, because an edit can hold a whole tree.

```lisp
(let ((tree (cl-structural-diff:node-from-object '(a b))))
  (handler-case (cl-structural-diff:apply-edits
                 tree (cl-structural-diff:sexp-to-script
                       '(:edit-script ((:delete (5) nil nil nil
                                        (:provenance nil :node 1 nil)))
                         ())))
    (cl-structural-diff:edit-error (condition)
      (cl-structural-diff:edit-error-reason condition))))
;; => :NO-SUCH-NODE
```

## source-encoding-error

Condition type, under `structural-diff-error`. A file of source is not
well-formed UTF-8, the encoding
[`read-source-file`](source.md#read-source-file) reads.

| Initarg | Reader | Meaning |
| --- | --- | --- |
| `:offset` | `source-encoding-error-offset` | The offset, in octets from the start of the file, of the first octet that doesn't start a well-formed sequence. `nil` by default. |

The report reads `The source is not well-formed UTF-8 at octet <offset>.`

## diff-fallback

Condition type, under `structural-diff-condition`. It says that part of a
result was reached by a more primitive comparison than the one asked for.
It is not an error and not a warning: signalled with `signal`, it does
nothing unless a handler is listening, and `signal` then returns `nil`.

[`diff`](edits.md#diff) signals one for each replace it makes because a
gap was over the budget, with the reason `:over-budget`, from
`:tree-edit-distance` and to `:replace`. The [source front end](source.md)
signals one for each region of source it can't read and keeps as opaque
text, with the reason `:unknown-reader-macro` or `:unparseable`, from
`:common-lisp` and to `:text`. The [git command](git.md) signals one for
each file it can't diff as source, from `:common-lisp`: with the reason
`:binary` to `:binary`, and with the reason `:not-utf-8` or `:error` to
`:lines`. A [merge](merge.md) signals one for each place it merges by
lines, from `:common-lisp` to `:lines`: [`merge-source`](merge.md#merge-source)
with the reason `:opaque` or `:over-budget`, and the merge driver of the
git command with the reason `:binary` (to `:binary`), `:not-utf-8` or
`:error`.

`diff-fallback` is a working name, and the slots may change before 0.1.0.

| Initarg | Reader | Meaning |
| --- | --- | --- |
| `:reason` | `diff-fallback-reason` | Why the comparison asked for was given up. |
| `:from` | `diff-fallback-from` | The comparison that was given up. |
| `:to` | `diff-fallback-to` | The more primitive comparison used in its place. |

Each defaults to `nil`, which means it isn't known. The report reads
`Fell back from <from> to <to> because of <reason>.`, with each value
printed as `~S` prints it.

```lisp
(handler-bind ((cl-structural-diff:diff-fallback
                 (lambda (condition)
                   (format t "~&~A~%" condition))))
  (signal 'cl-structural-diff:diff-fallback
          :reason :unbalanced :from :structural :to :lines))
;; prints: Fell back from :STRUCTURAL to :LINES because of :UNBALANCED.
```

The keywords in the example are made up. The library signals it with
its own reasons where it falls back: in the source reader, the diff, the
merge and the git command.

## merge-conflict

Condition type, under `structural-diff-condition`. A [merge](merge.md)
signals one for each conflict between its two sides. It is not an error
and not a warning: signalled with `signal`, it returns unless a handler
transfers control, and the conflict is then kept. A handler may resolve
it with the restarts `take-ours`, `take-theirs`, `take-base` and, for a
conflict of kind `:same-gap`, `take-both`.

| Initarg | Reader | Meaning |
| --- | --- | --- |
| `:conflict` | `merge-conflict-conflict` | The [conflict](merge.md#conflict): its kind and the edits of each side. `nil` by default. |

The report reads `The two sides of a merge conflict.` The edits are left
out of it, because they can hold whole trees.

```lisp
(handler-bind ((merge-conflict #'take-ours))
  (merge-trees (node-from-object '(a b c))
               (node-from-object '(a x c))
               (node-from-object '(a y c))))
;; => the tree of (A X C), and NIL
```

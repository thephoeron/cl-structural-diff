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
  diff-fallback                    (not an error, not a warning)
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
and when a child is not a node.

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

## diff-fallback

Condition type, under `structural-diff-condition`. It says that part of a
result was reached by a more primitive comparison than the one asked for.
It is not an error and not a warning: signalled with `signal`, it does
nothing unless a handler is listening, and `signal` then returns `nil`. No
part of the library signals one yet.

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

The keywords in the example are made up: the values the library will pass
are not settled yet.

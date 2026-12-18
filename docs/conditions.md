# Conditions

Package `cl-structural-diff/conditions`. The top-level package
`cl-structural-diff` exports the same symbols.

Every condition the library signals is a `structural-diff-condition`, so a
handler for that one type sees all of them.

```
structural-diff-condition
  structural-diff-error      (also an ERROR)
  diff-fallback              (not an error, not a warning)
```

## structural-diff-condition

Condition type. The root of the hierarchy. It is a `condition` and not an
`error`.

## structural-diff-error

Condition type, under `structural-diff-condition` and `error`. The root of
the library's errors: the call can't go on as asked. No part of the library
signals one yet.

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

# The source front end

Package `cl-structural-diff/source`. The top-level package
`cl-structural-diff` exports the same symbols.

This front end reads Common Lisp source text into a tree of
[nodes](nodes.md) and writes the tree back to the same text. Every
character is kept: comments, white space and the spelling of every token.
Nothing is evaluated, nothing is interned, and `cl:read` is never called.

```lisp
(defparameter *text* (format nil "(defun twice (n)~%  ;; Double it.~%  (* 2 n))~%"))
(defparameter *tree* (read-source *text*))

(node-kind *tree*)                                  ; => :SOURCE
(defparameter *defun* (aref (node-children *tree*) 0))
(map 'list #'node-kind (node-children *defun*))     ; => (:SYMBOL :SYMBOL :LIST :LIST)
(map 'list #'node-label (node-children *defun*))    ; => ("defun" "twice" NIL NIL)
(node-source-range *defun*)                         ; => (0 43 1 0 3 10)

(string= (write-source *tree*) *text*)              ; => T
(round-trip-p *text*)                               ; => T

;; Comments and white space are trivia, so they don't count for equality.
(node-equal *tree* (read-source "(defun twice (n) (* 2 n))"))   ; => T
;; The spelling of a token does.
(node-equal *tree* (read-source "(DEFUN twice (n) (* 2 n))"))   ; => NIL
```

The reader follows the standard syntax of the HyperSpec, sections 2.1 to
2.4, with the standard readtable. A file that changes its own syntax, with
`set-macro-character` or a library such as named-readtables, is read with
the standard syntax all the same, and what that syntax can't read is kept
as opaque text (see below).

## The tree

| Text | Kind | Label | Children |
| --- | --- | --- | --- |
| the whole text | `:source` | none | the top-level forms |
| `( ... )` | `:list` | none | the elements |
| `( ... . x)` | `:dotted-list` | none | the elements, then the tail |
| `#( ... )`, `#3( ... )` | `:vector` | `"#("`, `"#3("` | the elements |
| a symbol token, `#:foo` | `:symbol` | the token | none |
| a number token, `#x1F`, `#3r12` | `:number` | the token | none |
| `"..."` | `:string` | the text, quotes included | none |
| `#\a`, `#\Space` | `:character` | the text | none |
| `#*101` | `:bit-vector` | the text | none |
| `#1#` | `:label-reference` | the text | none |
| `'x` | `:quote` | `"'"` | `x` |
| `` `x `` | `:quasiquote` | ``"`"`` | `x` |
| `,x` | `:unquote` | `","` | `x` |
| `,@x` and `,.x` | `:unquote-splicing` | `",@"` or `",."` | `x` |
| `#'x` | `:function` | `"#'"` | `x` |
| `#.x` | `:read-eval` | `"#."` | `x` |
| `#+f x`, `#-f x` | `:reader-conditional` | `"#+"` or `"#-"` | `f`, then `x` |
| `#2A x` | `:array` | `"#2A"` | `x` |
| `#C x` | `:complex` | `"#C"` | `x` |
| `#S x` | `:structure` | `"#S"` | `x` |
| `#P x` | `:pathname` | `"#P"` | `x` |
| `#1= x` | `:label-definition` | `"#1="` | `x` |
| what can't be read | `:opaque` | the text | none |

What follows from the table:

- **A label is the text exactly as written.** `FOO`, `foo` and `|FOO|`
  are three labels, and so are `#x1F` and `#X1f`. Telling them apart or
  not belongs to the semantic levels above layout, after v0.1.
- **Tokens stay tokens.** No symbol is interned and no package is looked
  up, so `pkg::name` reads the same whether or not `pkg` exists.
- **Numbers are kept as text and never reprinted.** A token is a
  `:number` when it has the syntax of a number in CLHS 2.3.1 at input radix
  10 (`1.50`, `-3/4`, `6.02d23`), or is a rational after `#B`, `#O`, `#X`
  or `#nR` in that radix. Its label is still the text, so `1.50` stays
  `1.50`. Anything else is a `:symbol`, such as `1+` or `.e5`.
- **Both branches of `#+` and `#-` are kept,** whatever the features of
  the Lisp that reads them. The feature expression is the first child and
  the form the second.
- **`#.` is read and never evaluated.** The form after it is its child.

```lisp
(map 'list #'node-label (node-children (read-source "#+sbcl (fast) #-sbcl (slow)")))
;; => ("#+" "#-")

(map 'list (lambda (node) (list (node-kind node) (node-label node)))
     (node-children (read-source "1.50 #x1F 1+ |Foo| #:g")))
;; => ((:NUMBER "1.50") (:NUMBER "#x1F") (:SYMBOL "1+") (:SYMBOL "|Foo|") (:SYMBOL "#:g"))
```

## Trivia

The white space and the comments are trivia. A node's trivia (its
`node-trivia`) is `nil` or a property list with up to three keys, each
holding a list of pieces:

| Key | What it holds |
| --- | --- |
| `:before` | the trivia before the node; for the root, the comments that open the text (see below) |
| `:dot` | in a dotted list, the trivia before the dot |
| `:end` | in a list, a vector or the root, the trivia before the closing parenthesis or the end of the text |

A piece is a list of a keyword and a string:

| Piece | Text |
| --- | --- |
| `(:whitespace " ")` | tab, line feed, page, carriage return and space |
| `(:comment "; why")` | a line comment, up to its line end, which is the next piece |
| `(:block-comment "#\| ... \|#")` | a block comment; block comments nest |
| `(:byte-order-mark ...)` | the one character U+FEFF, when it is the very first character of the text |

```lisp
(node-trivia (aref (node-children *defun*) 3))
;; => (:BEFORE ((:WHITESPACE "
;;   ") (:COMMENT ";; Double it.") (:WHITESPACE "
;;   ")))
(node-trivia *tree*)
;; => (:END ((:WHITESPACE "
;; ")))
```

The comments that open a file belong to the file and not to its first
form. When the text starts with comments, and a blank line comes after
them before the first form, the trivia up to the last such blank line is
the root's `:before`, and a byte order mark goes there too. So a diff that
moves or deletes the first form leaves the file's opening comments where
they are. Trivia with no blank line between it and the first form stays
that form's, as a comment about it. A blank line is two line ends with
only white space between them; a carriage return and line feed count as
one.

```lisp
(node-trivia (read-source (format nil ";;; Shapes.~%~%(defun area ())~%")))
;; => (:BEFORE ((:COMMENT ";;; Shapes.") (:WHITESPACE "
;;
;; ")) :END ((:WHITESPACE "
;; ")))
```

Trivia is plain data: it compares with `equal` and prints readably, so an
edit script that holds source trees prints and reads back with
`script-to-sexp` and `sexp-to-script` ([edits](edits.md)). Trivia counts
neither for `node-hash` nor for `node-equal`, so at level 1 a reindent or a
changed comment is not a change to the tree. The [source diff](source-diff.md)
still shows it: it asks `diff` for `:trivia` edits, shows a changed comment
as a change of its own, and shows a change of white space only when asked.

## Source ranges

A node's `node-source-range` is a list of six integers:

| Part | Reader |
| --- | --- |
| the offset where the node starts | `source-range-start` |
| the offset where it ends, which is not part of it | `source-range-end` |
| the line where it starts | `source-range-start-line` |
| the column where it starts | `source-range-start-column` |
| the line where it ends | `source-range-end-line` |
| the column where it ends | `source-range-end-column` |

Offsets and columns count code points from 0, and lines count from 1. A
line ends at a line feed, at a carriage return and line feed, or at a
carriage return on its own. A node's range leaves out its `:before`
trivia and holds the rest, so a list's range runs from its open
parenthesis to the end of its closing one. The root's range is the whole
text, its `:before` included.

Code points are counted and not characters because ABCL and CMUCL hold a
string in UTF-16, where a code point above `#xFFFF` is two characters, and
the other five Lisps of CI hold it as one. A high surrogate followed by a
low one counts as the one code point the two stand for, the same rule as
for [hashing](nodes.md). So a range is the same on every implementation.

```lisp
(let ((range (node-source-range (aref (node-children *defun*) 3))))
  (list (source-range-start range) (source-range-end range)
        (source-range-start-line range) (source-range-start-column range)
        (source-range-end-line range) (source-range-end-column range)))
;; => (35 42 3 2 3 9)
```

Each reader signals `structural-diff-type-error` when its argument is not
a proper list of six non-negative integers.

## What can't be read

What the reader can't read becomes a node of kind `:opaque` whose label is
its text, and `diff-fallback` ([conditions](conditions.md)) is signalled
for it, from `:common-lisp` to `:text`, with one of two reasons:

- `:unknown-reader-macro`: a `#` followed by a character the standard
  leaves undefined (`#?`, `#!`, `#[`, `#{`, `#d` and the others), which a
  library's readtable would define.
- `:unparseable`: anything else the standard calls an error, such as
  `#<`, `#)`, a token of dots, a misplaced consing dot, `#*` with a digit
  that isn't a bit, `#x` with one that isn't hexadecimal, or text that
  ends inside a form.

How far an opaque region reaches:

- **Inside a list** it runs from where the trouble starts to just before
  the parenthesis that closes the list, and the list keeps its earlier
  elements. The scan for that parenthesis skips strings, `|...|`,
  backslash escapes, comments and `#\x`, so a `)` inside any of them
  doesn't end it.
- **At top level** it runs to the next line that starts with an open
  parenthesis, or to the end of the text. A form that ends inside, such as
  an unclosed list, is opaque from its own start.
- White space at the end of a region is left out of it and kept as
  trivia.

So one bad form can't swallow the rest of a file, and the round trip
holds whatever the text: an opaque node writes back its own text.

```lisp
(handler-bind ((diff-fallback (lambda (condition)
                                (print (diff-fallback-reason condition)))))
  (map 'list (lambda (node) (list (node-kind node) (node-label node)))
       (node-children (aref (node-children (read-source "(format nil #?\"Hi ${name}\") (next)")) 0))))
;; prints :UNKNOWN-READER-MACRO
;; => ((:SYMBOL "format") (:SYMBOL "nil") (:OPAQUE "#?\"Hi ${name}\""))
```

## read-source

Function. `(read-source text)`

The tree of the Common Lisp source `text`, a string: a node of kind
`:source` whose children are the top-level forms. `write-source` gives
`text` back exactly. Signals `structural-diff-type-error` when `text` is
not a string.

Children are read in a loop, so a long list doesn't use up the stack. The
reader recurses on nesting only.

## read-source-file

Function. `(read-source-file pathname)`

Two values: the tree of the source in the file `pathname`, and the text of
the file. The file is read as octets and decoded as UTF-8 by the library
itself, so all seven Lisps read it alike, whatever their default external
format. A code point that an implementation holds as two UTF-16 surrogates
becomes those two characters. Signals `source-encoding-error`
([conditions](conditions.md)) at the first octet that doesn't start a
well-formed UTF-8 sequence, as table 3-7 of the Unicode standard defines
one: no overlong forms, no surrogates and nothing past `#x10FFFF`. A byte
order mark at the start is kept as trivia.

## write-source

Function. `(write-source tree &optional stream)`

Writes `tree` back to text: to `stream` when it is given, returning `nil`,
and to a new string, which is returned, when it is not. For a tree that
`read-source` made, the text is the text it was read from. A tree put
together from such trees writes as its parts do, with `(` and `)` around a
list, a dotted list or a vector, and a `.` before the last child of a
dotted list. Signals `structural-diff-type-error` when a node is not a
node, when a label is neither `nil` nor a string, and when a piece of
trivia is not a list of a keyword and a string.

## round-trip-p

Function. `(round-trip-p text)`

True if `text` reads with `read-source` and writes back with
`write-source` to exactly `text`. When it doesn't, returns `nil` and, as a
second value, the offset in code points of the first place where the two
differ. It is a plain function with no test framework behind it, so any
test framework can call it, or none. Signals `structural-diff-type-error`
when `text` is not a string.

The tests check it on random text from the [source
generator](testing.md), on every file of this checkout, and over a sample
of Quicklisp: with 200 projects of the dist of 2026-11-29, all 4,330
files that are UTF-8 round-trip, and 5 are not UTF-8.

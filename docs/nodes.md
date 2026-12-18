# Nodes

Package `cl-structural-diff/nodes`. The top-level package
`cl-structural-diff` exports the same symbols.

Everything the library compares is a tree of nodes. This page covers the
node protocol, the standard node, content hashing and the equality of
trees. Nothing here is specific to Lisp data or to Lisp source: a front end
decides what a node stands for. The [in-memory front end](in-memory.md)
makes nodes from Lisp objects.

```lisp
(defparameter *sum*
  (make-node :call :label '+
             :children (list (make-node :number :label 1)
                             (make-node :number :label 2))))

(node-kind *sum*)                 ; => :CALL
(node-label *sum*)                ; => +
(node-size *sum*)                 ; => 3
(length (node-children *sum*))    ; => 2
```

## The node protocol

A node is whatever answers these eight generic functions. `node-equal`
reaches a node only through them.

| Function | Value |
| --- | --- |
| `node-kind` | A symbol, by convention a keyword, that says what sort of thing the node stands for. The front end that made the node chose it. |
| `node-label` | The object that tells the node from other nodes of its kind, such as the symbol or the number a leaf stands for. `nil` when the node has none. |
| `node-label-test` | The function that compares the node's label with another label, or `nil` when labels are compared the standard way. |
| `node-children` | The children, in order: a simple vector of nodes, empty for a leaf. It is part of the node and must not be changed. |
| `node-source-range` | Where the node was read from, or `nil` when it was not read from text. |
| `node-trivia` | The trivia around the node, such as white space and comments, or `nil` when there is none. |
| `node-hash` | The hash of the content of the node and of everything under it: an integer from 0 to 2^64 - 1. |
| `node-size` | The number of nodes in the tree whose root is the node, the node included: 1 for a leaf. |

The content of a node is its kind, its label and its children, in order.
The source range and the trivia are formatting. The core carries them and
never looks into them, their form is the front end's, and they count
neither for `node-hash` nor for `node-equal`. No front end fills them in
yet: the source reader of milestone 4 is the first that will.

The standard way to compare two labels is `string=` when both are strings
and `eql` otherwise. A string and an object that is not a string are never
the same.

## node

Class. The standard node. Make one with `make-node`; a node never changes
once it is made. `make-node` signals an error when a child is not of this
class, so a tree of standard nodes holds standard nodes only. A class of
your own that answers the protocol can be compared with `node-equal`, and
can't yet be a child of a standard node.

## make-node

Function. `(make-node kind &key label label-test children source-range trivia)`

A new node of kind `kind`, a symbol.

- `label` is any object.
- `children` is a proper list or a vector of nodes. It is copied, so
  changing it afterwards does not change the node.
- `label-test`, when given, is a function of two labels that returns true
  if they are the same. The label is then left out of the node's hash (see
  [Hashing](#hashing)).
- `source-range` and `trivia` are kept as they are given.

The hash and the size are worked out when the node is made, from the
children's, so making a node takes time in proportion to the number of its
children and not to the size of the tree under it.

An error of type
[`structural-diff-type-error`](conditions.md#structural-diff-type-error)
is signalled when `kind` is not a symbol and when a child is not a node.

```lisp
(handler-case (make-node "call")
  (structural-diff-type-error (condition)
    (list (type-error-datum condition)
          (type-error-expected-type condition))))
;; => ("call" SYMBOL)
```

## node-equal

Function. `(node-equal a b)`

True if the trees whose roots are the nodes `a` and `b` have the same
content: the same kind, labels that are the same, and children that are
`node-equal` one by one, in order. Source ranges and trivia do not count.

```lisp
(node-equal *sum*
            (make-node :call :label '+ :source-range '(0 . 7) :trivia " "
                       :children (vector (make-node :number :label 1)
                                         (make-node :number :label 2))))
;; => T
```

Labels are compared by the label test of `a`, or of `b` when `a` has none,
or the standard way when neither has one.

```lisp
(node-equal (make-node :word :label "Hello")
            (make-node :word :label "HELLO"))
;; => NIL

(node-equal (make-node :word :label "Hello" :label-test #'string-equal)
            (make-node :word :label "HELLO" :label-test #'string-equal))
;; => T
```

Three things to know:

- A label test should be an equivalence, and the two trees of one
  comparison should use the same one. `node-equal` checks neither.
- Give the test to both trees. A node with a label test and a node without
  one mostly have different hashes, because one hash leaves the label out
  and the other takes it in, and nodes with different hashes are never
  equal. A `"Hello"` node with `string-equal` as its test and a `"HELLO"`
  node with no test are not equal.
- `node-equal` recurses on the depth of a tree, never on the number of
  children a node has. A tree nested many thousands deep can use up the
  stack.

## Hashing

`node-hash` is a hash of a node's content. It is made of the node's kind,
its label, the number of its children and the hashes of its children, in
order. Two rules hold:

1. Trees that are `node-equal` have the same hash.
2. Trees with the same hash are very likely equal, and need not be. The
   hash is 64 bits and is not a cryptographic hash. `node-equal` uses it
   as a filter and then compares the trees, and so should anything else
   that needs a sure answer.

The hash is worked out in integer arithmetic modulo 2^64, from the names
of symbols and of their home packages, the code points of strings and the
values of numbers. It never uses `sxhash`, whose values differ between
implementations. So a tree has the same hash from one session to the next
and from one implementation to the next, within the limits below. The
tests pin 25 hashes to their values, four of them of strings with
characters above U+FFFF, and continuous integration runs those tests on
all seven implementations.

| Label | What counts for the hash |
| --- | --- |
| a string | the number of its code points and each code point, in order |
| a character | its code |
| a symbol | the name of its home package, or that it has none, and its own name |
| an integer | its sign and its magnitude, whatever its size |
| a ratio | its numerator and its denominator |
| a float | its sign, the number of digits of its format, and its value as an odd integer times a power of two |
| a complex number | its real part and its imaginary part |
| any other object | nothing: every such label counts the same |
| any label, when the node has a label test | nothing: every such label counts the same |

A label that is left out of the hash still counts for `node-equal`. Leaving
it out keeps rule 1 true for a test the hash knows nothing of, and costs
only that the hash tells fewer such nodes apart.

The step that combines a hash with a word is the library's own
construction around the mixing steps of SplitMix64 (Steele, Lea and Flood,
"Fast Splittable Pseudorandom Number Generators", OOPSLA 2014). It is not
a published hash function, nobody else has analysed it, and no collision
rate has been measured for it beyond the tests.

### Limits of "the same on every implementation"

- **Characters above U+FFFF.** Strings are hashed by code point and not
  by character, because implementations differ in what a character is.
  ABCL and CMUCL hold strings in UTF-16, so a code point above U+FFFF is
  two characters to them, a high surrogate and a low one, and one
  character to the others. In a string, a character whose code is a high
  surrogate, followed by one whose code is a low surrogate, counts as the
  one code point the two stand for, and the length that counts is the
  number of code points. So a string has the same hash on all seven. Four
  things follow:
  - A surrogate with no partner counts by its own code. Nothing is
    signalled.
  - The rule is the same on every implementation. Where surrogates are
    characters of their own, a string that holds a high one and then a
    low one has the hash of the string that holds the code point. The two
    strings are still not `node-equal`.
  - Only strings are read this way, and the names of symbols and packages
    with them. A label that is a single character above U+FFFF can't be
    made on ABCL and CMUCL at all.
  - Nothing is normalised. Two strings that differ only in their Unicode
    normalisation form have different hashes and are not equal.
- **Floats.** The hash takes a float apart with `integer-decode-float`,
  which gives the same answer wherever the float formats are the same.
  Single and double floats are the IEEE formats on the seven
  implementations in continuous integration. What a short float and a
  long float are differs between implementations, so their hashes can
  differ too.
- **Infinities and not-a-number.** Where an implementation has them and
  can't take them apart, they count by their format alone. The tests don't
  cover this.
- **Symbols.** A symbol's hash follows the name of its home package, so a
  symbol whose home is one implementation's own package has no
  counterpart elsewhere. Symbols of `common-lisp` and `keyword`, and of
  packages of your own, hash alike everywhere.
- **The version of the library.** The values may change before 0.1.0. Do
  not store them yet.

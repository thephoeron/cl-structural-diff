# The in-memory front end

Package `cl-structural-diff/in-memory`. The top-level package
`cl-structural-diff` exports the same symbols.

A front end makes trees of [nodes](nodes.md) from something outside the
library. This one makes them from Lisp objects that are already in memory:
conses, vectors, strings, symbols, numbers, characters, and instances of
classes you open up, and it makes objects back from those trees. It reads
nothing and evaluates nothing.

```lisp
(defparameter *tree* (node-from-object '(defun twice (n) (* 2 n))))

(node-kind *tree*)                                  ; => :LIST
(node-size *tree*)                                  ; => 9
(map 'list #'node-kind (node-children *tree*))      ; => (:SYMBOL :SYMBOL :LIST :LIST)
(node-label (aref (node-children *tree*) 0))        ; => DEFUN

(node-equal *tree*
            (node-from-object (list 'defun 'twice (list 'n) (list '* 2 'n))))
;; => T
(node-equal *tree* (node-from-object '(defun twice (n) (* n 2))))
;; => NIL
```

## node-from-object

Function. `(node-from-object object &key (test #'eql))`

A tree of nodes made from `object`. Nothing of `object` is changed.

| Object | Kind | Label | Children |
| --- | --- | --- | --- |
| `nil` | `:list` | none | none |
| a proper list | `:list` | none | its elements |
| a dotted list | `:dotted-list` | none | its elements, then its tail |
| a string | `:string` | a copy of the string | none |
| any other vector | `:vector` | none | its elements |
| a symbol other than `nil` | `:symbol` | the symbol | none |
| a number | `:number` | the number | none |
| a character | `:character` | the character | none |
| an object that `object-parts` opens | `:instance` | the name of its class | its parts |
| any other object | `:object` | the object | none |

What follows from the table:

- `nil` is the empty list and never a symbol: `'()` and `'nil` are the
  same object, and the library can't tell which was meant.
- A list and a vector with the same elements are different trees. So are
  `(1 2 3)` and `(1 2 . 3)`.
- A vector with a fill pointer counts up to its fill pointer. A bit vector
  is a `:vector` of numbers.
- Strings are the same when they are `string=`, so case counts. Any two
  kinds of string with the same characters are the same.
- Numbers are the same when they are `eql`: `1` and `1.0` differ, and so
  do `1.0f0` and `1.0d0`.
- An array of more than one dimension, a hash table, a function, a
  pathname, a structure and an instance of a class are `:object` leaves
  unless `object-parts` opens them.

`test` compares the labels of `:object` leaves. It is a function of two
such objects that returns true if they are the same, and `eql` by default.
It should be an equivalence. It is used for no other kind of node.

```lisp
(defclass point ()
  ((x :initarg :x :reader point-x)
   (y :initarg :y :reader point-y)))

(defparameter *p* (make-instance 'point :x 1 :y 2))

(node-kind (node-from-object *p*))                  ; => :OBJECT

(node-equal (node-from-object *p*)
            (node-from-object (make-instance 'point :x 1 :y 2)))
;; => NIL

(flet ((same-point-p (a b)
         (and (= (point-x a) (point-x b))
              (= (point-y a) (point-y b)))))
  (node-equal (node-from-object *p* :test #'same-point-p)
              (node-from-object (make-instance 'point :x 1 :y 2)
                                :test #'same-point-p)))
;; => T
```

The label of an `:object` leaf is left out of its hash, because a hash
can't agree with a test it knows nothing of. All `:object` leaves have one
hash, and `node-equal` then asks the test. See
[Hashing](nodes.md#hashing).

The tree shares nothing with `object` that can change, except the objects
that are labels of `:object` leaves. Strings are copied. A symbol, a
number and a character can't change.

### Long and deep objects

A list is walked along its conses in a loop, and so is a vector, so a very
long one does not use up the stack, and the time a tree takes to make
grows in proportion to the number of its nodes. The tests make trees from
lists of 100000 elements. The walk does recurse on nesting, once for each list
inside a list, vector inside a vector, and so on, so an object nested many
thousands deep can use up the stack.

### Circular and shared structure

A circular structure can't be made into a tree. `node-from-object` signals
an error of type
[`circular-structure-error`](conditions.md#circular-structure-error) when
it reaches a list, a vector or an opened object again from inside that
same object, and when the tail of a list comes back to one of the list's
own conses. The error carries the object that was reached again: for a
tail that comes round, the first cons it comes back to.

```lisp
(defparameter *ring* (list 1 2 3))
(setf (cdr (last *ring*)) *ring*)

(handler-case (node-from-object *ring*)
  (circular-structure-error (condition)
    (eq (circular-structure-error-object condition) *ring*)))
;; => T
```

Shared structure is not circular and is not an error. An object that is
reached twice, and never from inside itself, becomes two equal subtrees.
The tree does not record that they were one object.

```lisp
(defparameter *part* (list 'a 'b))
(node-size (node-from-object (list *part* *part*)))   ; => 7
```

Sharing turns up where you may not expect it: a compiler may make equal
parts of one quoted constant the same object. SBCL's file compiler was
seen to do so while this was built. It makes no difference to the tree.

## object-parts

Generic function. `(object-parts object)`

It says what the parts of an object are, for `node-from-object`. It
returns two values: a proper list or a vector of the parts, in order, and
true if the object is to be opened up. When the second value is true the
object becomes a node of kind `:instance`, whose label is the name of the
object's class and whose children are made from the parts. When it is
false the object is an `:object` leaf.

The default method returns false, so a class is a leaf until a method
opens it. The function is called only for objects that are not lists,
vectors, symbols, numbers or characters.

```lisp
(defmethod object-parts ((object point))
  (values (list (point-x object) (point-y object)) t))

(node-kind (node-from-object *p*))                  ; => :INSTANCE
(node-label (node-from-object *p*))                 ; => POINT
(map 'list #'node-label (node-children (node-from-object *p*)))
;; => (1 2)

(node-equal (node-from-object *p*)
            (node-from-object (make-instance 'point :x 1 :y 2)))
;; => T
```

Two instances are then the same when their classes have the same name and
their parts are the same, in order. Parts are positions, not names: a
method that lists slots in a fixed order gives trees that compare slot by
slot.

## object-from-node

Function. `(object-from-node node &key make-instance)`

The Lisp object that the tree whose root is `node` stands for: what
`node-from-object` makes a node from, given that node back. Use it to see
what [`apply-edits`](edits.md#apply-edits) made.

```lisp
(object-from-node (node-from-object '(a "b" #(1 2) . c)))
;; => (A "b" #(1 2) . C)
```

- A list, a dotted list, a vector and a string are made new. The vector is
  a simple vector, and the string is a copy of the label.
- A symbol, a number, a character and an object of kind `:object` are the
  label itself.
- An instance can't be made from its parts by this front end, which
  doesn't know how. `make-instance`, when given, is a function of the name
  of the class and the list of the objects its parts stand for, and makes
  it. Without it, a node of kind `:instance` signals an error of type
  `structural-diff-type-error`.
- A node of a kind this front end does not make signals an error of type
  `structural-diff-type-error` too.

## Not here yet

- There is no height of a tree in the protocol. The matcher of milestone 3
  counts nodes instead, so it may never be needed.

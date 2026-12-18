;;;; src/nodes.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tree model.  Everything the library compares is a tree of nodes,
;;;; and a node is whatever answers the node protocol: the generic
;;;; functions NODE-KIND, NODE-LABEL, NODE-LABEL-TEST, NODE-CHILDREN,
;;;; NODE-SOURCE-RANGE, NODE-TRIVIA, NODE-HASH and NODE-SIZE.  MAKE-NODE
;;;; makes the standard kind of node, which never changes once it is made.
;;;;
;;;; Nothing here is specific to Lisp.  A kind is a symbol, a label is any
;;;; object, and children are a vector of nodes: a front end decides what
;;;; they stand for.  The in-memory front end (src/in-memory.lisp) makes
;;;; nodes from Lisp objects; a syntax definition will make the same nodes
;;;; from source text.
;;;;
;;;; Every node carries a hash of its content: its kind, its label and its
;;;; children, in order.  The source range and the trivia are formatting,
;;;; and they are left out.  The hash is worked out in integer arithmetic
;;;; modulo 2^64 from the names of symbols, the code points of strings and
;;;; the values of numbers.  It never uses SXHASH, whose values differ between
;;;; implementations, so one tree has one hash on every implementation
;;;; (docs/nodes.md gives the limits of that).
;;;;
;;;; Two trees that are equal by NODE-EQUAL have the same hash.  Two trees
;;;; with the same hash are very likely equal and need not be: the hash is
;;;; a filter, and NODE-EQUAL gives the answer.
;;;;
;;;; Children are walked as sequences.  The functions here recurse on the
;;;; depth of a tree and never on the number of children a node has.

(in-package #:cl-structural-diff/nodes)

;;; Hashing.
;;;
;;; MIX is one step: it folds one word into a hash.  The three lines after
;;; the first are the mixing steps of SplitMix64 (Steele, Lea and Flood,
;;; "Fast Splittable Pseudorandom Number Generators", OOPSLA 2014, as
;;; Vigna's public-domain splitmix64.c states them).  The first line, which
;;; brings the hash and the word together, is this library's own.  For a
;;; fixed hash MIX is one-to-one in the word, and for a fixed word it is
;;; one-to-one in the hash, so a step by itself never loses a difference.
;;; It is not a cryptographic hash.

(defun mix (hash word)
  "HASH combined with WORD.  Both are integers from 0 to 2^64 - 1, and so
is the result."
  (let ((z (ldb (byte 64 0) (+ (* hash #x9E3779B97F4A7C15) word 1))))
    (setf z (ldb (byte 64 0) (* (logxor z (ash z -30)) #xBF58476D1CE4E5B9)))
    (setf z (ldb (byte 64 0) (* (logxor z (ash z -27)) #x94D049BB133111EB)))
    (logxor z (ash z -31))))

(defun mix-integer (hash integer)
  "HASH combined with INTEGER, an integer of any size: its sign, the number
of 64-bit words its magnitude takes, and those words, lowest first."
  (let* ((magnitude (abs integer))
         (words (ceiling (integer-length magnitude) 64)))
    (setf hash (mix (mix hash (1+ (signum integer))) words))
    (dotimes (index words hash)
      (setf hash (mix hash (ldb (byte 64 (* 64 index)) magnitude))))))

(defun code-point-at (string index end)
  "Two values: the code point of STRING that starts at INDEX, and the index
after it.  END is the length of STRING.  A character whose code is a high
surrogate, followed by one whose code is a low surrogate, is the one code
point the two stand for in UTF-16.  Any other character is its own code,
and so is a surrogate with no partner."
  (let ((code (char-code (char string index))))
    (if (and (<= #xD800 code #xDBFF) (< (1+ index) end))
        (let ((next (char-code (char string (1+ index)))))
          (if (<= #xDC00 next #xDFFF)
              (values (+ #x10000 (ash (- code #xD800) 10) (- next #xDC00))
                      (+ index 2))
              (values code (1+ index))))
        (values code (1+ index)))))

(defun mix-string (hash string)
  "HASH combined with STRING: the number of its code points, and each code
point.  Only the characters count, so two strings that are STRING= give
the same result whatever kind of string each is.

Code points are counted and not characters, because implementations
differ in what a character is.  Some hold a string in UTF-16, and a code
point above #xFFFF is then two characters, a high surrogate and a low
one; to the others it is one character.  Read by code point, the string
is the same everywhere.  The rule is the same on every implementation, so
where surrogates are characters of their own, a string that holds a pair
of them has the hash of the string that holds the code point."
  (let ((end (length string))
        (count 0))
    (loop with index = 0
          while (< index end)
          do (setf index (nth-value 1 (code-point-at string index end)))
             (incf count))
    (setf hash (mix hash count))
    (loop with index = 0
          while (< index end)
          do (multiple-value-bind (code next) (code-point-at string index end)
               (setf hash (mix hash code)
                     index next)))
    hash))

(defun mix-symbol (hash symbol)
  "HASH combined with SYMBOL: the name of its home package, if it has one,
and its own name."
  (let ((package (symbol-package symbol)))
    (mix-string (if package
                    (mix-string (mix hash 1) (package-name package))
                    (mix hash 0))
                (symbol-name symbol))))

(defun mix-float (hash float)
  "HASH combined with FLOAT: its sign, the number of digits of its format,
and its value as an odd integer times a power of two.  Those say which
float it is whatever way the implementation holds it.  A float that can't
be taken apart (an infinity or a not-a-number, where an implementation has
them) counts by its format alone."
  (multiple-value-bind (significand exponent sign)
      (handler-case (integer-decode-float float)
        (error () (values 0 0 0)))
    ;; Take the factors of two out of the significand.  The lowest set bit
    ;; of an integer is (LOGAND N (- N)).
    (let ((shift (max 0 (1- (integer-length (logand significand (- significand)))))))
      (mix-integer (mix-integer (mix (mix hash (1+ sign)) (float-digits float))
                                (ash significand (- shift)))
                   ;; The exponent an implementation gives with a zero
                   ;; significand is its own choice, so it is left out.
                   (if (zerop significand)
                       0
                       (+ exponent shift))))))

(defun mix-number (hash number)
  "HASH combined with NUMBER: a word for the kind of number it is, then its
value.  Numbers that are EQL give the same result."
  (typecase number
    (integer (mix-integer (mix hash 4) number))
    (ratio (mix-integer (mix-integer (mix hash 5) (numerator number))
                        (denominator number)))
    (float (mix-float (mix hash 6) number))
    (t (mix-number (mix-number (mix hash 7) (realpart number))
                   (imagpart number)))))

(defun mix-label (hash label)
  "HASH combined with LABEL.  A string, a character, a symbol and a number
each count by their content.  Any other object is compared by identity,
which can't be hashed the same way everywhere, so it is left out: every
such label gives the same result."
  (typecase label
    (string (mix-string (mix hash 1) label))
    (character (mix (mix hash 2) (char-code label)))
    (symbol (mix-symbol (mix hash 3) label))
    (number (mix-number hash label))
    (t (mix hash 0))))

;;; The protocol.

(defgeneric node-kind (node)
  (:documentation "The kind of NODE: a symbol, by convention a keyword, that says what sort
of thing the node stands for.  The front end that made the node chose it."))

(defgeneric node-label (node)
  (:documentation "The label of NODE: the object that tells NODE from other nodes of its
kind, such as the symbol or the number a leaf stands for.  NIL when the
node has none."))

(defgeneric node-label-test (node)
  (:documentation "The function that compares the label of NODE with another label, or
NIL when labels are compared the standard way: two strings with STRING=,
anything else with EQL.  When it is not NIL the label is left out of
NODE-HASH, because no hash can agree with a test it knows nothing of."))

(defgeneric node-children (node)
  (:documentation "The children of NODE, in order: a simple vector of nodes, empty for a
leaf.  It is part of NODE and must not be changed."))

(defgeneric node-source-range (node)
  (:documentation "Where NODE was read from, or NIL when it was not read from text.  The
core carries it and never looks into it: its form is the front end's.  It
is formatting, and it counts neither for NODE-HASH nor for NODE-EQUAL."))

(defgeneric node-trivia (node)
  (:documentation "The trivia around NODE, such as white space and comments, or NIL when
there is none.  The core carries it and never looks into it: its form is
the front end's.  It is formatting, and it counts neither for NODE-HASH
nor for NODE-EQUAL."))

(defgeneric node-hash (node)
  (:documentation "The hash of the content of NODE and of everything under it: an integer
from 0 to 2^64 - 1.  Trees that are NODE-EQUAL have the same hash.  Trees
with the same hash are very likely equal, and only NODE-EQUAL says so."))

(defgeneric node-size (node)
  (:documentation "The number of nodes in the tree whose root is NODE, NODE included: 1
for a leaf."))

(defclass node ()
  ((kind :initarg :kind :reader node-kind)
   (label :initarg :label :reader node-label)
   (label-test :initarg :label-test :reader node-label-test)
   (children :initarg :children :reader node-children)
   (source-range :initarg :source-range :reader node-source-range)
   (trivia :initarg :trivia :reader node-trivia)
   (hash :initarg :hash :reader node-hash)
   (size :initarg :size :reader node-size))
  (:documentation "The standard node.  Make one with MAKE-NODE, which works out the hash
and the size; a node never changes once it is made."))

(defun make-node (kind &key label label-test children source-range trivia)
  "A new node of kind KIND, a symbol.  LABEL is any object, and CHILDREN a
proper list or a vector of nodes, which is copied.  LABEL-TEST, when given,
is a function of two labels that says whether they are the same, and the
label is then left out of the node's hash.  SOURCE-RANGE and TRIVIA are
kept as they are given.  An error of type STRUCTURAL-DIFF-TYPE-ERROR is
signalled when KIND is not a symbol and when a child is not a node."
  (unless (symbolp kind)
    (error 'structural-diff-type-error :datum kind :expected-type 'symbol))
  ;; The copy is made with MAKE-ARRAY and not with MAP or COERCE, which
  ;; were seen to take time that grows with the square of the length of a
  ;; list on ABCL 1.9.2.
  (let* ((children (make-array (length children) :initial-contents children))
         (size 1)
         (hash (mix (if label-test
                        (mix (mix-symbol 0 kind) 0)
                        (mix-label (mix-symbol 0 kind) label))
                    (length children))))
    (loop for child across children
          do (unless (typep child 'node)
               (error 'structural-diff-type-error :datum child :expected-type 'node))
             (setf hash (mix hash (node-hash child)))
             (incf size (node-size child)))
    (make-instance 'node :kind kind :label label :label-test label-test
                         :children children :source-range source-range
                         :trivia trivia :hash hash :size size)))

;;; Equality.

(defun label-equal (a b)
  "True if the labels A and B are the same the standard way: two strings
by STRING=, anything else by EQL."
  (if (stringp a)
      (and (stringp b) (string= a b))
      (eql a b)))

(defun node-equal (a b)
  "True if the trees whose roots are the nodes A and B have the same
content: the same kind, labels that are the same, and children that are
NODE-EQUAL one by one, in order.  Labels are compared by the label test of
A, or of B when A has none, or the standard way when neither has one: two
strings with STRING=, anything else with EQL.  Source ranges and trivia do
not count."
  (or (eq a b)
      (and (= (node-hash a) (node-hash b))
           (eq (node-kind a) (node-kind b))
           (= (length (node-children a)) (length (node-children b)))
           (funcall (or (node-label-test a) (node-label-test b) #'label-equal)
                    (node-label a) (node-label b))
           (every #'node-equal (node-children a) (node-children b)))))

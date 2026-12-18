;;;; tests/nodes.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tree model: the node protocol, the hash and the equality of trees.
;;;; The nodes here are made by hand with MAKE-NODE.  The nodes the
;;;; in-memory front end makes are tested in tests/in-memory.lisp.

(in-package #:cl-structural-diff/tests)

(define-group nodes
  ;; The protocol.
  (check "a node keeps what it is made with"
         (let* ((child (make-node :leaf :label 1))
                (node (make-node :branch :label "b" :label-test #'equal
                                         :children (list child)
                                         :source-range '(3 . 9) :trivia " ; note")))
           (equal (list (node-kind node) (node-label node)
                        (eq (node-label-test node) #'equal)
                        (eq (aref (node-children node) 0) child)
                        (length (node-children node))
                        (node-source-range node) (node-trivia node))
                  '(:branch "b" t t 1 (3 . 9) " ; note"))))
  (check "a node made from a kind alone has no label, test, children, range or trivia"
         (let ((node (make-node :leaf)))
           (equal (list (node-kind node) (node-label node) (node-label-test node)
                        (length (node-children node))
                        (node-source-range node) (node-trivia node) (node-size node))
                  '(:leaf nil nil 0 nil nil 1))))
  (check "children are taken from a list or a vector and kept as a simple vector"
         (let ((a (make-node :a))
               (b (make-node :b)))
           (equal (list (typep (node-children (make-node :n :children (list a b))) 'simple-vector)
                        (typep (node-children (make-node :n :children (vector a b))) 'simple-vector)
                        (typep (node-children (make-node :n :children '())) 'simple-vector)
                        (kinds-of (node-children (make-node :n :children (list a b))))
                        (kinds-of (node-children
                                   (make-node :n :children (make-array 3 :initial-contents (list b a b)
                                                                        :fill-pointer 2)))))
                  '(t t t (:a :b) (:b :a)))))
  (check "a node copies the children it is given"
         (let* ((a (make-node :a))
                (given (vector a a))
                (node (make-node :n :children given)))
           (setf (aref given 0) (make-node :b))
           (equal (list (eq given (node-children node))
                        (kinds-of (node-children node)))
                  '(nil (:a :a)))))
  (check "make-node refuses a kind that is not a symbol"
         (equal (list (signals-p 'structural-diff-type-error (lambda () (make-node "list")))
                      (signals-p 'structural-diff-type-error (lambda () (make-node 7)))
                      (signals-p 'type-error (lambda () (make-node "list")))
                      (signals-p 'structural-diff-type-error (lambda () (make-node 'list)))
                      (signals-p 'structural-diff-type-error (lambda () (make-node nil)))
                      (handler-case (make-node "list")
                        (structural-diff-type-error (condition)
                          (list (type-error-datum condition)
                                (type-error-expected-type condition)))))
                '(t t t nil nil ("list" symbol))))
  (check "make-node refuses a child that is not a node"
         (equal (list (signals-p 'structural-diff-type-error
                                 (lambda () (make-node :n :children (list (make-node :a) :b))))
                      (signals-p 'structural-diff-type-error
                                 (lambda () (make-node :n :children (vector "a"))))
                      (handler-case (make-node :n :children (list 5))
                        (structural-diff-type-error (condition)
                          (list (type-error-datum condition)
                                (type-error-expected-type condition)))))
                '(t t (5 node))))
  (check "node-size counts the node and everything under it"
         (let* ((leaf (make-node :leaf))
                (pair (make-node :pair :children (list leaf leaf)))
                (top (make-node :top :children (list pair leaf pair))))
           (equal (list (node-size leaf) (node-size pair) (node-size top))
                  '(1 3 8))))
  (check "the protocol is generic functions, so another class can answer it"
         (equal (mapcar (lambda (function) (typep function 'generic-function))
                        (list #'node-kind #'node-label #'node-label-test #'node-children
                              #'node-source-range #'node-trivia #'node-hash #'node-size))
                '(t t t t t t t t)))
  ;; The hash.
  ;; With a hash of 0 and a word one below the constant MIX multiplies by,
  ;; MIX is the first step of SplitMix64 from seed 0, and with a hash of 1
  ;; it is the second.  The answers are the first two values of Vigna's
  ;; splitmix64.c from seed 0.
  (check "mix: known answers of SplitMix64"
         (equal (list (mix 0 (1- #x9E3779B97F4A7C15))
                      (mix 1 (1- #x9E3779B97F4A7C15)))
                '(#xE220A8397B1DCDAF #x6E789E6AA1B965F4)))
  ;; These answers were worked out by this library on SBCL.  They are here
  ;; so that every implementation is held to the same ones.
  (check "node-hash: the same answers on every implementation"
         (equal (mapcar #'node-hash
                        (list (make-node :leaf)
                              (make-node :leaf :label "label")
                              (make-node :leaf :label #\x)
                              (make-node :leaf :label 'car)
                              (make-node :leaf :label :key)
                              (make-node :leaf :label 42)
                              (make-node :leaf :label (- (expt 2 100)))
                              (make-node :leaf :label -7/3)
                              (make-node :leaf :label 1.5f0)
                              (make-node :leaf :label 1.5d0)
                              (make-node :leaf :label 0.0f0)
                              (make-node :leaf :label -0.375d0)
                              (make-node :leaf :label #c(1 -2))
                              (make-node :leaf :label (list 1))
                              (make-node 'car)
                              (make-node :branch :label "b"
                                                 :children (list (make-node :leaf :label 1)
                                                                 (make-node :leaf :label 2)))))
                '(#x9EE6C72490665170 #x11651E93D36C847B #x244907A374533CA2 #xEABE5CCABB4A1CED
                  #x3B5DBD84D0D18EDB #x171EF5F6A6B2C670 #x02B13D9EFF57C6B2 #xDB1CBAAD3EEC353E
                  #xD72C57D52609F768 #xD0F5195876C1CAC2 #x630CF560E5D5AF2B #x3837630DFD04D2A7
                  #x1DEA9CBD21BBC103 #xC3AB2ABAB3067DC4 #x85433AC9091ECCBF #xAFD9D9C42D4EDA00)))
  ;; Strings are hashed by code point.  An implementation that holds
  ;; strings in UTF-16 has two characters for a code point above #xFFFF,
  ;; and STRING-OF-CODE-POINTS makes the string each implementation has.
  ;; These answers too were worked out on SBCL.
  (check "node-hash: strings with characters above U+FFFF have the same answers on every implementation"
         (equal (mapcar (lambda (code-points)
                          (node-hash (make-node :leaf :label (apply #'string-of-code-points
                                                                    code-points))))
                        '((#x10000) (#x10FFFD) (97 #x1F600 98) (#xFFFD #x10000 #xE000)))
                '(#x57F9D720916AF5B0 #x502A8D5C05CFB265 #x26EE70D32920AEFE #x481876AA8EEEAF34)))
  (check "mix-string: the number of code points, and then each code point"
         (every (lambda (code-points)
                  (= (mix-string 7 (apply #'string-of-code-points code-points))
                     (mixed 7 code-points)))
                '(() (97) (97 98 99) (#xD7FF #xE000 #xFFFD) (#x1F600) (97 #x1F600 98)
                  (#x10000 #x10FFFD) (#x1F600 #x1F600 97))))
  ;; The two helpers those checks and the next ones stand on.
  (check "code-units: the code point where characters reach it, and two surrogates where they stop short"
         (equal (list (code-units '(97 #xFFFD #x10000 #x1F600 #x10FFFF) #x110000)
                      (code-units '(97 #xFFFD #x10000 #x1F600 #x10FFFF) #x10000)
                      (code-units '() #x10000))
                '((97 #xFFFD #x10000 #x1F600 #x10FFFF)
                  (97 #xFFFD #xD800 #xDC00 #xD83D #xDE00 #xDBFF #xDFFF)
                  ())))
  (check "string-of-codes: a string where every code has a character, and NIL where one has none"
         (equal (list (string-of-codes 97 98)
                      (string-of-codes)
                      (string-of-codes 97 char-code-limit))
                '("ab" "" nil)))
  ;; The next two checks need strings that hold surrogates as characters.
  ;; An implementation that has no such characters has no such strings,
  ;; and there the checks have nothing to look at.  The deliberate breaks
  ;; show that they do look on SBCL.
  (check "mix-string: a high surrogate and the low surrogate after it are one code point"
         (every (lambda (pair)
                  (destructuring-bind (codes code-points) pair
                    (let ((string (apply #'string-of-codes codes)))
                      (or (null string)
                          (= (mix-string 7 string) (mixed 7 code-points))))))
                '(((#xD83D #xDE00) (#x1F600))
                  ((#xD800 #xDC00) (#x10000))
                  ((#xDBFF #xDFFF) (#x10FFFF))
                  ((97 #xD83D #xDE00 98) (97 #x1F600 98))
                  ((#xD83D #xDE00 #xD83D #xDE00) (#x1F600 #x1F600))
                  ((#xD83D #xD83D #xDE00) (#xD83D #x1F600))
                  ((#xD83D #xDE00 #xDE00) (#x1F600 #xDE00)))))
  (check "mix-string: a surrogate with no partner is its own code"
         (every (lambda (codes)
                  (let ((string (apply #'string-of-codes codes)))
                    (or (null string)
                        (= (mix-string 7 string) (mixed 7 codes)))))
                '((#xD83D) (#xDE00) (97 #xD83D) (#xD83D 97) (#xDE00 #xD83D)
                  (#xD7FF #xDC00) (#xDC00 #xDC00) (#xD800 #xDBFF) (#xD800 #xE000))))
  (check "the hash is an integer from 0 to 2^64 - 1"
         (every (lambda (node) (typep (node-hash node) '(integer 0 #xFFFFFFFFFFFFFFFF)))
                (list (make-node :leaf)
                      (make-node :leaf :label (expt 2 200))
                      (make-node :branch :children (list (make-node :leaf) (make-node :leaf))))))
  (check "the hash depends on the kind: its name and its package"
         (all-different-p (mapcar #'node-hash
                                  (list (make-node :list) (make-node :lis) (make-node 'list)
                                        (make-node (make-symbol "LIST")) (make-node nil)))))
  (check "the hash depends on the label: strings, characters, symbols and numbers by content"
         (all-different-p (mapcar (lambda (label) (node-hash (make-node :leaf :label label)))
                                  (list "a" "b" "ab" "" "A" #\a #\b 'a :a 'b 0 1 2 -1
                                        (expt 2 64) (1+ (expt 2 64)) (expt 2 128) (- (expt 2 64))
                                        1/2 2/3 -1/2 1/3 1.0f0 1.0d0 -1.0f0 2.0f0 0.5f0 0.0f0
                                        #c(1 2) #c(2 1) #c(1.0f0 2.0f0)))))
  (check "labels that are the same have the same hash"
         (equal (list (= (node-hash (make-node :leaf :label "abc"))
                         (node-hash (make-node :leaf :label (make-array 5 :element-type 'character
                                                                          :initial-contents "abcde"
                                                                          :fill-pointer 3))))
                      (= (node-hash (make-node :leaf :label (expt 2 90)))
                         (node-hash (make-node :leaf :label (* (expt 2 45) (expt 2 45)))))
                      (= (node-hash (make-node :leaf :label 0.75f0))
                         (node-hash (make-node :leaf :label (/ 3.0f0 4))))
                      (= (node-hash (make-node :leaf :label #c(1 2)))
                         (node-hash (make-node :leaf :label (complex 1 2)))))
                '(t t t t)))
  (check "a symbol with no package counts by its name"
         (equal (list (= (node-hash (make-node :leaf :label (make-symbol "A")))
                         (node-hash (make-node :leaf :label (make-symbol "A"))))
                      (= (node-hash (make-node :leaf :label (make-symbol "A")))
                         (node-hash (make-node :leaf :label (make-symbol "B"))))
                      (= (node-hash (make-node :leaf :label (make-symbol "A")))
                         (node-hash (make-node :leaf :label :a))))
                '(t nil nil)))
  (check "a label that is compared by identity is left out of the hash"
         (equal (list (= (node-hash (make-node :leaf :label (list 1)))
                         (node-hash (make-node :leaf :label (list 2))))
                      (= (node-hash (make-node :leaf :label (list 1)))
                         (node-hash (make-node :leaf :label 1))))
                '(t nil)))
  (check "a label under a label test is left out of the hash"
         (equal (list (= (node-hash (make-node :leaf :label "one" :label-test #'equalp))
                         (node-hash (make-node :leaf :label "two" :label-test #'equalp)))
                      (= (node-hash (make-node :leaf :label "one" :label-test #'equalp))
                         (node-hash (make-node :leaf :label "one"))))
                '(t nil)))
  (check "the hash depends on the children: which, how many, in what order, how nested"
         (let ((a (make-node :leaf :label 'a))
               (b (make-node :leaf :label 'b)))
           (all-different-p
            (mapcar #'node-hash
                    (list (make-node :n)
                          (make-node :n :children (list a))
                          (make-node :n :children (list b))
                          (make-node :n :children (list a b))
                          (make-node :n :children (list b a))
                          (make-node :n :children (list a a))
                          (make-node :n :children (list a b b))
                          (make-node :n :children (list (make-node :n :children (list a)) b))
                          (make-node :n :children (list a (make-node :n :children (list b))))
                          (make-node :n :children (list (make-node :n :children (list a b)))))))))
  (check "the source range and the trivia are left out of the hash and of node-equal"
         (let ((plain (make-node :leaf :label 1))
               (placed (make-node :leaf :label 1 :source-range '(0 . 1) :trivia "  ")))
           (equal (list (= (node-hash plain) (node-hash placed))
                        (node-equal plain placed))
                  '(t t))))
  ;; Equality.
  (check "node-equal: a node equals itself and a tree made the same way"
         (flet ((tree ()
                  (make-node :top :label "t"
                                  :children (list (make-node :leaf :label 1)
                                                  (make-node :mid :children
                                                             (list (make-node :leaf :label 'x)))))))
           ;; A node is itself even under a label test that says no.
           (let ((one (tree))
                 (odd (make-node :leaf :label 1 :label-test (constantly nil))))
             (equal (list (node-equal one one) (node-equal one (tree)) (node-equal odd odd))
                    '(t t t)))))
  (check "node-equal: the kind, the label, the number of children and each child count"
         (let* ((a (make-node :leaf :label 'a))
                (b (make-node :leaf :label 'b))
                (base (make-node :n :label 1 :children (list a b))))
           (equal (list (node-equal base (make-node :m :label 1 :children (list a b)))
                        (node-equal base (make-node :n :label 2 :children (list a b)))
                        (node-equal base (make-node :n :label 1 :children (list a)))
                        (node-equal base (make-node :n :label 1 :children (list a b b)))
                        (node-equal base (make-node :n :label 1 :children (list a a)))
                        (node-equal base (make-node :n :label 1 :children (list b a)))
                        (node-equal base (make-node :n :label 1 :children (list a b))))
                  '(nil nil nil nil nil nil t))))
  (check "node-equal: two strings are compared with STRING=, other labels with EQL"
         (let ((cell (list 1)))
           (flet ((same (one other)
                    (node-equal (make-node :leaf :label one) (make-node :leaf :label other))))
             (equal (list (same "abc" (copy-seq "abc"))
                          (same "abc" "abd")
                          (same "abc" "ABC")
                          (same "a" :a)
                          (same :a "a")
                          (same 1 1)
                          (same 1 1.0f0)
                          (same 'a 'a)
                          (same cell cell)
                          (same cell (list 1)))
                    '(t nil nil nil nil t nil t t nil)))))
  (check "node-equal: the label test of the first node is used, or else of the second"
         (flet ((leaf (label &optional test)
                  (make-node :leaf :label label :label-test test)))
           (equal (list (node-equal (leaf (list 1) #'equal) (leaf (list 1) #'equal))
                        (node-equal (leaf (list 1) #'equal) (leaf (list 2) #'equal))
                        (node-equal (leaf (list 1) #'equal) (leaf (list 1)))
                        (node-equal (leaf (list 1)) (leaf (list 1) #'equal))
                        (node-equal (leaf (list 1)) (leaf (list 1)))
                        ;; The first node's test is the one that is called.
                        (node-equal (leaf (list 1) (constantly t)) (leaf (list 2) (constantly nil)))
                        (node-equal (leaf (list 1) (constantly nil)) (leaf (list 1) (constantly t))))
                  '(t nil t t nil t nil))))
  ;; Two nodes of the class COLLIDING-NODE have the same hash whatever they
  ;; hold, as two unlike trees would in a collision of the real hash.
  (check "node-equal: nodes with the same hash are still compared part by part"
         (let ((a (make-node :leaf :label 'a))
               (b (make-node :leaf :label 'b)))
           (flet ((same (one other)
                    (node-equal (collide one) (collide other))))
             (equal (list (same (make-node :n) (make-node :m))
                          (same (make-node :n :label 1) (make-node :n :label 2))
                          (same (make-node :n :children (list a)) (make-node :n :children (list a a)))
                          (same (make-node :n :children (list a b)) (make-node :n :children (list a a)))
                          (same (make-node :n :label 1 :children (list a b))
                                (make-node :n :label 1 :children (list a b)))
                          (same (make-node :n :label "a") (make-node :n :label :a))
                          (same (make-node :n :label :a) (make-node :n :label "a"))
                          (same (make-node :n :label "a") (make-node :n :label "b"))
                          (same (make-node :n :label "a") (make-node :n :label "A"))
                          (same (make-node :n :label "a") (make-node :n :label (copy-seq "a"))))
                    '(nil nil nil nil t nil nil nil nil t)))))
  (check "a node with a great many children is made and compared"
         (let* ((leaf (make-node :leaf :label 0))
                (one (make-node :wide :children (make-list 100000 :initial-element leaf)))
                (other (make-node :wide :children (make-array 100000 :initial-element leaf))))
           (equal (list (node-size one) (node-equal one other))
                  '(100001 t)))))

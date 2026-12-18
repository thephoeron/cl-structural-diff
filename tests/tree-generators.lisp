;;;; tests/tree-generators.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The generators of random trees and of random edits to them
;;;; (tests/generators/).  The tests of the library lean on them, so they
;;;; are tested here on their own, against answers worked out by hand.

(in-package #:cl-structural-diff/tests)

(defun sample-tree ()
  "A new tree with every shape in it: (a (b c) #(d e) (f . g))."
  (list 'a (list 'b 'c) (vector 'd 'e) (cons 'f 'g)))

(defun edited (edits)
  "For each of EDITS, the tree it makes of the sample tree."
  (mapcar (lambda (edit) (edited-tree (sample-tree) edit)) edits))

(defun trees-from-seeds (count size)
  "The random trees of at most SIZE nodes from the seeds 0 up to COUNT."
  (loop for seed below count
        collect (random-tree (make-rng seed) size)))

(defun edits-from-seeds (count tree size)
  "The descriptions of the random edits to TREE from the seeds 0 up to
COUNT."
  (loop for seed below count
        collect (nth-value 1 (random-edit (make-rng seed) tree size))))

(defun pool-atom-p (tree)
  "True if TREE is one of the atoms of the pool."
  (integerp (position tree *atoms* :test #'equal)))

(defun proper-list-p (tree)
  "True if TREE is a proper list with something in it."
  (and (consp tree) (null (cdr (last tree)))))

(defun dotted-list-p (tree)
  "True if TREE is a dotted list."
  (and (consp tree) (not (null (cdr (last tree))))))

(defun plain-vector-p (tree)
  "True if TREE is a vector that is no string."
  (and (vectorp tree) (not (stringp tree))))

(define-group tree-generators
  ;; Random trees.
  (check "the pool is 26 atoms of every sort, with NIL first"
         (equal (list (length *atoms*) (aref *atoms* 0)
                      (count-if #'numberp *atoms*) (count-if #'characterp *atoms*)
                      (count-if #'stringp *atoms*) (count-if #'symbolp *atoms*)
                      (all-different-p (map 'list #'prin1-to-string *atoms*)))
                '(26 nil 11 3 4 8 t)))
  (check-none "random-atom: every atom of the pool is drawn"
              (let ((drawn (let ((rng (make-rng 1)))
                             (loop repeat 2000 collect (random-atom rng)))))
                (remove-if (lambda (atom) (member atom drawn :test #'equal))
                           (coerce *atoms* 'list))))
  ;; These answers were worked out by these generators on SBCL.  They are
  ;; here so that every implementation is held to the same ones.
  (check "random-tree: the same answers on every implementation"
         (same-tree-p (mapcar (lambda (seed) (random-tree (make-rng seed) 12))
                              '(7 8 13 14 16 22 24 25 33))
                      '(((#(t) :b) nil . :a)
                        #((-1180591620717411303424) (#(-1)) 1.5f0 lambda "hello")
                        (((-1 . :b) "two words") -1 0 -1 . -3/4)
                        #((nil #\Space) #((#() 1)) car)
                        (((-1180591620717411303424 #\a -1 . "two words")) lambda . "")
                        (("two words") (#(("") nil) . t) 1180591620717411303424)
                        ((((42)) . 42) 2.5d0 "hello")
                        "a"
                        -3/4)))
  (check-trials "trials: a random tree is never larger than the size asked for"
      (rng size :count 300 :max-size 40)
    (<= 1 (tree-size (random-tree rng size)) (max 1 size)))
  (check "random-tree: a size below 2 gives an atom"
         (equal (list (every #'pool-atom-p (trees-from-seeds 100 1))
                      (every #'pool-atom-p (trees-from-seeds 100 0))
                      (every #'pool-atom-p (trees-from-seeds 100 -3))
                      (every #'pool-atom-p (trees-from-seeds 100 2)))
                '(t t t nil)))
  (check "random-tree: every shape is made, the empty ones too"
         (let ((trees (trees-from-seeds 300 10)))
           (equal (mapcar (lambda (predicate) (plusp (count-if predicate trees)))
                          (list #'null #'proper-list-p #'dotted-list-p #'plain-vector-p
                                #'stringp #'numberp #'characterp #'keywordp
                                (lambda (tree) (equalp tree (vector)))
                                (lambda (tree) (= 10 (tree-size tree)))
                                (lambda (tree) (some #'consp (tree-children tree)))
                                (lambda (tree) (some #'plain-vector-p (tree-children tree)))))
                  '(t t t t t t t t t t t t))))
  ;; Reading trees.
  (check "tree-children: the elements of a list or vector, the tail of a dotted list last"
         (let ((tree (list 1 2)))
           (equal (list (tree-children '(1 (2) 3)) (tree-children '(1 2 . 3))
                        (tree-children '(a . b)) (tree-children (vector 1 2))
                        (tree-children (vector)) (tree-children "ab")
                        (tree-children 'a) (tree-children 7) (tree-children nil)
                        (eq (tree-children tree) tree))
                  '((1 (2) 3) (1 2 3) (a b) (1 2) () () () () () nil))))
  (check "tree-size: the tree itself and everything in it"
         (equal (mapcar #'tree-size
                        (list nil 'a "abc" '(a) '(a . b) (vector) (vector 1 (list 2 3))
                              '(1 (2 (3 . 4)) #(5))))
                '(1 1 1 2 3 1 5 9)))
  (check "tree-paths: the root first, then every node in reading order"
         (equal (list (tree-paths '(a (b . c) #(d)))
                      (tree-paths 'a)
                      (tree-paths nil)
                      (tree-paths "ab"))
                '((() (0) (1) (1 0) (1 1) (2) (2 0)) (()) (()) (()))))
  (check-trials "trials: a tree has one path for each of its nodes"
      (rng size :count 100 :max-size 30)
    (let ((tree (random-tree rng size)))
      (= (length (tree-paths tree)) (tree-size tree))))
  (check "tree-ref: the node a path leads to"
         (let ((tree '(a (b . c) #(d "e"))))
           (equal (mapcar (lambda (path) (tree-ref tree path))
                          '((0) (1) (1 0) (1 1) (2 1) ()))
                  (list 'a '(b . c) 'b 'c "e" tree))))
  (check "same-tree-p: the shape, the children one by one, and the leaves"
         (equal (list (same-tree-p '(1 "a" #(b)) (list 1 (copy-seq "a") (vector 'b)))
                      (same-tree-p '(a . b) (cons 'a 'b))
                      (same-tree-p nil '())
                      (same-tree-p (expt 2 70) (expt 2 70))
                      (same-tree-p #\a #\a)
                      (same-tree-p '(1 2) '(1 3))
                      (same-tree-p '(1 2) (vector 1 2))
                      (same-tree-p '(1 2) '(1 . 2))
                      (same-tree-p '(1 2 . 3) '(1 2 3))
                      (same-tree-p '(1 2) '(1 2 3))
                      (same-tree-p '(1 (2)) '(1 (3)))
                      (same-tree-p (vector 1 2) (vector 1 3))
                      (same-tree-p "a" "A")
                      (same-tree-p "a" 'a)
                      (same-tree-p 'a "a")
                      (same-tree-p 1 1.0f0)
                      (same-tree-p nil (vector))
                      (same-tree-p "" nil)
                      (same-tree-p #\a #\A))
                '(t t t t t nil nil nil nil nil nil nil nil nil nil nil nil nil nil)))
  ;; Edits.  The sample tree is (a (b c) #(d e) (f . g)).
  (check "edited-tree: replace puts a tree in place of a node"
         (same-tree-p (edited '((:replace (1 0) x) (:replace (2 1) (x y)) (:replace (3 1) x)
                                (:replace (3) #(x)) (:replace () x)))
                      '((a (x c) #(d e) (f . g)) (a (b c) #(d (x y)) (f . g))
                        (a (b c) #(d e) (f . x)) (a (b c) #(d e) #(x)) x)))
  (check "edited-tree: insert puts a tree among the children of a node"
         (same-tree-p (edited '((:insert (1) 1 x) (:insert (1) 0 x) (:insert (2) 2 x)
                                (:insert () 0 (x)) (:insert () 4 x)))
                      '((a (b x c) #(d e) (f . g)) (a (x b c) #(d e) (f . g))
                        (a (b c) #(d e x) (f . g)) ((x) a (b c) #(d e) (f . g))
                        (a (b c) #(d e) (f . g) x))))
  (check "edited-tree: delete takes a node out"
         (same-tree-p (edited '((:delete (0)) (:delete (3)) (:delete (1 1)) (:delete (2 0))))
                      '(((b c) #(d e) (f . g)) (a (b c) #(d e))
                        (a (b) #(d e) (f . g)) (a (b c) #(e) (f . g)))))
  ;; The path a node moves to is a path in the tree without the node.
  (check "edited-tree: move takes a node out and puts it in somewhere else"
         (same-tree-p (edited '((:move (0) (1) 2) (:move (1 1) () 0) (:move (1) (1) 0)
                                (:move (0) () 3) (:move (2 0) (2) 1)))
                      '(((b c) #(d e a) (f . g)) (c a (b) #(d e) (f . g))
                        (a #((b c) d e) (f . g)) ((b c) #(d e) (f . g) a)
                        (a (b c) #(e d) (f . g)))))
  (check "edited-tree: wrap puts a node in a list of its own"
         (same-tree-p (edited '((:wrap (1)) (:wrap (0)) (:wrap (2 1)) (:wrap (3 0)) (:wrap ())))
                      '((a ((b c)) #(d e) (f . g)) ((a) (b c) #(d e) (f . g))
                        (a (b c) #(d (e)) (f . g)) (a (b c) #(d e) ((f) . g))
                        ((a (b c) #(d e) (f . g))))))
  (check "edited-tree: unwrap puts the children of a node in its place"
         (same-tree-p (edited '((:unwrap (1)) (:unwrap (2)) (:unwrap (3)) (:unwrap (0))))
                      '((a b c #(d e) (f . g)) (a (b c) d e (f . g))
                        (a (b c) #(d e) f g) ((b c) #(d e) (f . g)))))
  (check "edited-tree: an edit of a kind it does not know is an error"
         (equal (list (signals-p 'error (lambda () (edited-tree (sample-tree) '(:shuffle (0)))))
                      (signals-p 'error (lambda () (edited-tree (sample-tree) '(:wrap (0))))))
                '(t nil)))
  (check "edited-tree: the tree it is given is left as it was"
         (let ((tree (sample-tree)))
           (mapc (lambda (edit) (edited-tree tree edit))
                 '((:replace (2 1) x) (:insert (2) 0 x) (:insert (1) 0 x) (:delete (2 0))
                   (:delete (1 0)) (:move (2 0) (1) 0) (:move (1 0) (2) 0) (:wrap (2 0))
                   (:wrap (3 0)) (:unwrap (1)) (:unwrap (2)) (:replace (3 1) x)))
           (same-tree-p tree (sample-tree))))
  ;; Random edits.
  (check "random-edit: the same answers on every implementation"
         (same-tree-p (edits-from-seeds 25 (sample-tree) 3)
                      '((:insert () 4 (-3/4 "two words")) (:unwrap (2)) (:wrap (2))
                        (:move (1) (1) 2) (:wrap (1 1)) (:delete (0)) (:delete (1))
                        (:move (2) () 3) (:wrap (1)) (:wrap (1 1)) (:wrap (2))
                        (:move (1) (1) 2) (:move (3) (2) 0) (:insert () 1 (car "two words"))
                        (:delete (1 0)) (:unwrap (1)) (:unwrap (2)) (:move (1) () 3)
                        (:wrap (1 0)) (:replace (2) ("hello")) (:replace (3) ("" . -3/4))
                        (:insert (2) 2 :a) (:delete (2 1)) (:wrap (0))
                        (:replace (0) #(nil car)))))
  (check-none "random-edit: every kind of edit is made"
              (set-difference '(:replace :insert :delete :move :wrap :unwrap)
                              (mapcar #'first (edits-from-seeds 200 (sample-tree) 3))))
  ;; An atom has no children to insert among, delete, move or unwrap.
  (check "random-edit: a tree that is an atom is replaced or wrapped"
         (let ((found (remove-duplicates (mapcar (lambda (edit) (list (first edit) (second edit)))
                                                 (edits-from-seeds 200 'a 3))
                                         :test #'equal)))
           (equal (list (set-difference found '((:replace ()) (:wrap ())) :test #'equal)
                        (set-difference '((:replace ()) (:wrap ())) found :test #'equal))
                  '(() ()))))
  (check-trials "trials: the description of a random edit makes the same tree again"
      (rng size :count 300 :max-size 30)
    (let ((tree (random-tree rng size)))
      (multiple-value-bind (new edit) (random-edit rng tree 5)
        (same-tree-p new (edited-tree tree edit)))))
  (check-trials "trials: a random edit leaves the tree it is given as it was"
      (rng size :count 200 :max-size 30)
    (let* ((seed (rng-next rng))
           (tree (random-tree (make-rng seed) size)))
      (random-edit rng tree 5)
      (same-tree-p tree (random-tree (make-rng seed) size))))
  ;; A wrap adds one node, and an insert or a replace at most the tree it
  ;; brings in.
  (check-trials "trials: a random edit brings in a tree of at most the size asked for"
      (rng size :count 300 :max-size 30)
    (let ((tree (random-tree rng size)))
      (<= (tree-size (random-edit rng tree 3)) (+ 3 (tree-size tree)))))
  (check-trials "trials: random edits are described in order, each against the tree before it"
      (rng size :count 200 :max-size 30)
    (let ((tree (random-tree rng size)))
      (multiple-value-bind (last edits) (random-edits rng tree 4 3)
        (equal (list (length edits)
                     (same-tree-p last (reduce #'edited-tree edits :initial-value tree)))
               '(4 t)))))
  (check "random-edits: no edits give the tree itself and no descriptions"
         (let* ((tree (sample-tree))
                (values (multiple-value-list (random-edits (make-rng 1) tree 0 3))))
           (equal (list (eq (first values) tree) (rest values))
                  '(t (()))))))

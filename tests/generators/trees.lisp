;;;; tests/generators/trees.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Random trees.  A tree here is an s-expression, and this file has its
;;;; own account of one, written without the library:
;;;;
;;;;   a proper list, NIL included    its children are its elements
;;;;   a dotted list                  its elements, then its tail
;;;;   a vector that is no string     its elements
;;;;   anything else                  a leaf
;;;;
;;;; Every choice is made with the harness's generator and with functions
;;;; whose results the standard fixes, so one seed gives one tree on every
;;;; implementation.  The atoms come from a small pool on purpose: trees
;;;; made from it repeat themselves, and repeats are what matching has to
;;;; deal with.

(in-package #:cl-structural-diff/generators)

(defparameter *atoms*
  (vector nil 0 1 -1 42 (expt 2 70) (- (expt 2 70)) 1/2 -3/4 1.5f0 -0.25f0 2.5d0
          #\a #\Z #\Space "" "a" "hello" "two words"
          :a :b :c 'car 'quote 'lambda 't)
  "The atoms a random tree is made of.  NIL comes first, so that the others
can be drawn without it.")

(defun random-atom (rng)
  "An atom of the pool, each equally likely.  NIL is one of them."
  (aref *atoms* (rng-below rng (length *atoms*))))

(defun random-children (rng budget)
  "A list of random trees with at most BUDGET nodes between them.  It may
stop early, so it may be empty whatever BUDGET is."
  (loop while (and (plusp budget) (plusp (rng-below rng 8)))
        collect (let ((share (1+ (rng-below rng budget))))
                  (decf budget share)
                  (random-tree rng share))))

(defun random-tree (rng size)
  "A random tree of at most SIZE nodes, or of one node if SIZE is less than
1: an atom, a proper list, a vector, or a dotted list whose tail is an atom
other than NIL."
  (let ((shape (rng-below rng 8)))
    (cond ((or (< size 2) (< shape 2))
           (random-atom rng))
          ((< shape 6)
           (random-children rng (1- size)))
          ((< shape 7)
           (coerce (random-children rng (1- size)) 'simple-vector))
          (t
           (append (random-children rng (- size 2))
                   (aref *atoms* (1+ (rng-below rng (1- (length *atoms*))))))))))

(defun tree-shape (tree)
  "What TREE is: :LIST for a proper list, :DOTTED for a dotted list,
:VECTOR for a vector that is no string, and :LEAF for anything else."
  (cond ((null tree) :list)
        ((consp tree) (if (null (cdr (last tree))) :list :dotted))
        ((stringp tree) :leaf)
        ((vectorp tree) :vector)
        (t :leaf)))

(defun tree-children (tree)
  "The children of TREE, as a new list: the elements of a list or of a
vector that is no string, with the tail of a dotted list as its last
child.  A leaf has none."
  (case (tree-shape tree)
    (:list (copy-list tree))
    (:dotted (loop for cell = tree then (cdr cell)
                   while (consp cell)
                   collect (car cell) into elements
                   finally (return (append elements (list cell)))))
    (:vector (coerce tree 'list))
    (t '())))

(defun tree-size (tree)
  "The number of nodes of TREE: 1 for the tree itself and the sizes of its
children."
  (1+ (reduce #'+ (mapcar #'tree-size (tree-children tree)))))

(defun tree-paths (tree)
  "The path of every node of TREE, the root's first and the rest in the
order a reader meets them.  A path is the list of child indexes that leads
from the root to a node; the root's path is the empty list."
  (cons '()
        (loop for child in (tree-children tree)
              for index from 0
              append (mapcar (lambda (path) (cons index path))
                             (tree-paths child)))))

(defun tree-ref (tree path)
  "The node of TREE at PATH, a list of child indexes."
  (dolist (index path tree)
    (setf tree (nth index (tree-children tree)))))

(defun same-leaf-p (a b)
  "True if the leaves A and B are the same: two strings by STRING=,
anything else by EQL."
  (if (stringp a)
      (and (stringp b) (string= a b))
      (eql a b)))

(defun same-tree-p (a b)
  "True if the trees A and B are the same: the same shape, with children
that are the same one by one, and leaves that are the same.  Two strings
are the same when they are STRING=, any other two leaves when they are EQL."
  (let ((shape (tree-shape a))
        (children-a (tree-children a))
        (children-b (tree-children b)))
    (and (eq shape (tree-shape b))
         (= (length children-a) (length children-b))
         (if (eq shape :leaf)
             (same-leaf-p a b)
             (every #'same-tree-p children-a children-b)))))

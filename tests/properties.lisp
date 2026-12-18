;;;; tests/properties.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The properties of diff, apply-edits and invert, run as seeded trials
;;;; on random trees and random edits of them, and the scripts that every
;;;; implementation must give.

(in-package #:cl-structural-diff/tests)

(defun random-pair (rng size)
  "A random tree of SIZE nodes or fewer and a random edit of it, of up to
eight edits."
  (let ((tree (random-tree rng size)))
    (values tree (random-edits rng tree (rng-below rng 9) 8))))

(defun random-keys (rng)
  "Random keyword arguments for DIFF: a budget of 64, 8 or 0, and a
min-size of 1, 2 or 3."
  (list :budget (aref #(64 8 0) (rng-below rng 3))
        :min-size (1+ (rng-below rng 3))))

(defun random-subset (rng edits)
  "Some of EDITS, in order, no two of which overlap: each edit is taken or
left at random, and left when it overlaps one already taken."
  (let ((taken '()))
    (dolist (edit edits (nreverse taken))
      (when (and (zerop (rng-below rng 2))
                 (notany (lambda (other) (edits-overlap-p edit other)) taken))
        (push edit taken)))))

(defun scripts-digest (count size)
  "The hash of the scripts, as SCRIPT-TO-SEXP prints them, of COUNT diffs
of random trees of SIZE nodes or fewer with no floats in them, drawn from
the seed 1."
  (let ((rng (make-rng 1)))
    (node-hash
     (node-from-object
      (loop repeat count
            collect (multiple-value-bind (tree edited) (random-pair rng size)
                      (script-to-sexp (apply #'diff (tree (without-floats tree))
                                             (tree (without-floats edited))
                                             (random-keys rng)))))))))

(define-group properties
  (check-trials "trials: applying (diff a b) to a gives b"
      (rng size :count 400 :max-size 50)
    (multiple-value-bind (tree edited) (random-pair rng size)
      (let ((a (tree tree))
            (b (tree edited)))
        (node-equal (apply-edits a (apply #'diff a b (random-keys rng))) b))))
  (check-trials "trials: the inverse of (diff a b) makes b back into a"
      (rng size :count 400 :max-size 50)
    (multiple-value-bind (tree edited) (random-pair rng size)
      (let* ((a (tree tree))
             (b (tree edited))
             (script (apply #'diff a b (random-keys rng))))
        (node-equal (apply-edits b (invert script a)) a))))
  (check-trials "trials: (diff a a) is empty"
      (rng size :count 200 :max-size 50)
    (let ((a (tree (random-tree rng size))))
      (equal (script-edits (apply #'diff a a (random-keys rng))) '())))
  (check-trials "trials: any subset of edits that don't overlap applies to a tree"
      (rng size :count 400 :max-size 50)
    (multiple-value-bind (tree edited) (random-pair rng size)
      (let* ((a (tree tree))
             (script (apply #'diff a (tree edited) (random-keys rng))))
        (typep (apply-edits a (random-subset rng (script-edits script))) 'node))))
  (check-trials "trials: a script read back from its print applies the same"
      (rng size :count 200 :max-size 50)
    (multiple-value-bind (tree edited) (random-pair rng size)
      (let* ((a (tree tree))
             (b (tree edited))
             (script (apply #'diff a b (random-keys rng)))
             (again (sexp-to-script (script-to-sexp script))))
        (equal (list (equal (script-to-sexp again) (script-to-sexp script))
                     (node-equal (apply-edits a again) b))
               '(t t)))))
  ;; A move of a subtree of N nodes costs 1 in SCRIPT-COST, and a delete
  ;; and an insert of N nodes each in the tree edit distance, which has no
  ;; moves.  Counted that way, a script is a way to make b of a by the
  ;; steps of the tree edit distance, so it can't cost less.
  (check-trials "trials: a script with its moves counted as deletes and inserts costs no less than the tree edit distance"
      (rng size :count 200 :max-size 20)
    (multiple-value-bind (tree edited) (random-pair rng size)
      (let* ((a (tree tree))
             (b (tree edited))
             (script (diff a b)))
        (<= (tree-edit-distance a b)
            (+ (script-cost a script)
               (loop for edit in (script-edits script)
                     when (eq (edit-kind edit) :move)
                       sum (1- (* 2 (node-size (node-at a (edit-path edit))))))))))))

;;; The same scripts everywhere.

(define-group pinned-scripts
  ;; These answers were worked out by this library on SBCL.  They are here
  ;; so that every implementation is held to the same ones.
  (check "small diffs give the same scripts on every implementation"
         (equal (list (diff-brief '(defun f (x) (+ x 1)) '(defun f (x y) (+ x (* y 2))))
                      (diff-brief '(a (b c) d e) '(e a b c (d)))
                      (diff-brief #(1 2 3 4) #(4 1 3 2) :budget 0))
                '(((:insert () (:at (2) 1) y nil) (:replace (3 2) nil (* y 2) nil))
                  ((:move (3) (:at () 0) nil nil) (:replace (1) nil b nil)
                   (:replace (2) nil c nil) (:insert () (:at () 3) (d) nil))
                  ((:move (3) (:at () 0) nil nil) (:move (2) (:at () 1) nil nil)))))
  ;; 300 diffs of trees of up to 30 nodes, of which 72 fall back to a
  ;; replace over the budget.
  (check "random diffs give the same scripts on every implementation"
         (= (scripts-digest 300 30) #x3AFA8AB15428DD5)))

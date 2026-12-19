;;;; tests/matching.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Matching, seen through the scripts DIFF makes and their equal regions,
;;;; and the measures the matcher uses: SIMILARITY, EQUIVALENT-P with the
;;;; hook for levels, and the exact tree edit distance.

(in-package #:cl-structural-diff/tests)

;;; A level of the tests' own: two trees are the same at it when their
;;; roots have the same kind.  It shows that DIFF and EQUIVALENT-P go
;;; through the hook.
(defmethod level-equal-p ((level (eql :probe-kind)) a b)
  (eq (node-kind a) (node-kind b)))

(define-group matching
  ;; Identical subtrees.
  (check "identical subtrees are matched wherever they sit, so they move"
         (equal (diff-brief '((x y) a (p q)) '((p q) a (x y)))
                '((:move (2) (:at () 0) nil nil)
                  (:move (1) (:at () 0) nil nil))))
  (check "of equal subtrees of the base, the one at the same path is taken first"
         (equal (list (regions-of (diff (tree '((a b) c (a b))) (tree '((a b) (a b)))))
                      (regions-of (diff (tree '((a b) (x (a b)))) (tree '(y (z (a b)))))))
                '((((0) (0)) ((2) (1)))
                  (((1 1) (1 1))))))
  (check "of equal subtrees under the partner of the parent, the one at the same index comes before the others"
         (equal (regions-of (diff (tree '(x (a b) (a b))) (tree '(y z (a b)))))
                '(((2) (2)))))
  (check "then a child of the partner of the parent"
         (equal (regions-of (diff (tree '((q (a b)) (a b))) (tree '(z w (a b)))))
                '(((1) (2)))))
  (check "then the first a reader meets"
         (equal (regions-of (diff (tree '((q (a b)) (r (a b)))) (tree '((s w (a b))))))
                '(((0 1) (0 2)))))
  (check "the largest subtree is matched first"
         (equal (list (regions-of (diff (tree '((a b) ((a b) c))) (tree '(((a b) c) (a b)))))
                      (diff-brief '(((a b) c)) '((a b) ((a b) c))))
                '((((1) (0)) ((0) (1)))
                  ((:insert () (:at () 0) (a b) nil)))))
  (check "a subtree smaller than MIN-SIZE is not matched across the tree"
         (equal (list (diff-brief '((a b) x (c)) '(x (c (a b))))
                      (diff-brief '((a b) x (c)) '(x (c (a b))) :min-size 4))
                '(((:move (0) (:at (2) 1) nil nil))
                  ((:delete (0) nil nil nil)
                   (:insert () (:at (2) 1) (a b) nil)))))
  (check "two nodes are paired only when they have the same kind and label"
         ;; EQUALP for the vector, which EQUAL compares with EQ.
         (equal (list (equalp (diff-brief '(a) #(a)) '((:replace () nil #(a) nil)))
                      (diff-brief "abc" "abd")
                      (diff-brief 'a 'b)
                      (diff-brief '(1 x) '(1.0 x)))
                '(t
                  ((:replace () nil "abd" nil))
                  ((:replace () nil b nil))
                  ((:replace (0) nil 1.0 nil)))))
  (check "strings are paired by STRING=, so equal strings are not edits"
         (equal (diff-brief (list "a" (copy-seq "b")) (list (copy-seq "a") "b")) '()))
  ;; Aligning children.
  (check "children that line up stay, and the rest are inserted, deleted or replaced"
         (equal (list (diff-brief '(a b c d) '(a x c d e))
                      (diff-brief '(() x) '(x (y))))
                '(((:replace (1) nil x nil)
                   (:insert () (:at () 4) e nil))
                  ((:delete (0) nil nil nil)
                   (:insert () (:at () 2) (y) nil)))))
  (check "equal children that don't line up are moved"
         (equal (diff-brief '(1 2 3) '(3 1 2))
                '((:move (2) (:at () 0) nil nil))))
  (check "a child that is paired is matched in turn, and so on down"
         (equal (diff-brief '(defun f (x) (+ x 1)) '(defun f (x) (+ x 2)))
                '((:replace (3 2) nil 2 nil))))
  (check "a gap with nothing left over on one side is only inserts or only deletes"
         (equal (list (diff-brief '(a d) '(a b c d))
                      (diff-brief '(a b c d) '(a d)))
                '(((:insert () (:at () 1) b nil) (:insert () (:at () 1) c nil))
                  ((:delete (1) nil nil nil) (:delete (2) nil nil nil)))))
  ;; The gaps.
  (check "a new node around a run of nodes is a wrap"
         ;; With no budget, too: a wrap is found before the gap is matched.
         (equal (list (diff-brief '(x a b y) '(x (a b) y))
                      (diff-brief '(x a b y) '(x (a b) y) :budget 0))
                (let ((wrap '((:insert () (:at () 1) () :wrap)
                              (:move (1) (:in 0 () 0) nil :wrap)
                              (:move (2) (:in 0 () 0) nil :wrap))))
                  (list wrap wrap))))
  (check "a node taken away from around its children is an unwrap"
         (equal (list (diff-brief '(a (b c) d) '(a b c d))
                      (diff-brief '(a (b c) d) '(a b c d) :budget 0))
                (let ((unwrap '((:move (1 0) (:at () 1) nil :unwrap)
                                (:move (1 1) (:at () 1) nil :unwrap)
                                (:delete (1) nil nil :unwrap))))
                  (list unwrap unwrap))))
  (check "children that land in another order, or apart, are no unwrap"
         (equal (list (diff-brief '(a (b c) d) '(a c b d) :min-size 1)
                      (diff-brief '(a (b c) d) '(a b x c d)))
                '(((:move (1 1) (:at () 1) nil nil)
                   (:move (1 0) (:at () 1) nil nil)
                   (:delete (1) nil nil nil))
                  ((:move (1 0) (:at () 1) nil nil)
                   (:insert () (:at () 1) x nil)
                   (:move (1 1) (:at () 1) nil nil)
                   (:delete (1) nil nil nil)))))
  (check "under the budget, the exact tree edit distance pairs what is left"
         (equal (diff-brief '(k (f a b) z) '(k (g (f a c)) z))
                '((:insert () (:at () 1) (g) nil)
                  (:move (1) (:in 0 () 1) nil nil)
                  (:replace (1 2) nil c nil))))
  (check "nodes left over facing each other under the budget are replaced"
         (equal (diff-brief '(a b) '(a c))
                '((:replace (1) nil c nil))))
  (check "over the budget, nodes are paired by similarity and matched in turn"
         (equal (diff-brief '((f 1 2 3)) '((f 1 2 4)) :budget 0)
                '((:replace (0 3) nil 4 nil))))
  (check "over the budget, nodes less similar than the threshold are replaced"
         (equal (diff-brief '((f 1 2 3)) '((f 1 2 4)) :budget 0 :threshold 4/5)
                '((:replace (0) nil (f 1 2 4) nil))))
  (check "over the budget, the first of equally similar nodes is taken"
         (equal (diff-brief '((f 1) (f 2)) '((f 3)) :budget 0 :threshold 1/4)
                '((:delete (1) nil nil nil) (:replace (0 1) nil 3 nil))))
  (check "a replace over the budget signals diff-fallback and says so"
         (let* ((signalled '())
                (script (handler-bind ((diff-fallback
                                         (lambda (condition)
                                           (push (list (diff-fallback-reason condition)
                                                       (diff-fallback-from condition)
                                                       (diff-fallback-to condition))
                                                 signalled))))
                          (diff (tree '(a b)) (tree '(a c)) :budget 0))))
           (equal (list signalled
                        (provenance-fallback (edit-provenance (first (script-edits script))))
                        (provenance-fallback (edit-provenance
                                              (first (script-edits (diff (tree '(a b)) (tree '(a c))))))))
                  '(((:over-budget :tree-edit-distance :replace)) :over-budget nil))))
  (check "a replace that is not over the budget signals nothing"
         (equal (signals-p 'diff-fallback (lambda () (diff (tree '(a b)) (tree '(a c))))) nil))
  ;; Determinism.
  (check "hash values never choose: trees whose hashes all collide give the same script"
         (let ((base '((a b) c (a b) (d (a b))))
               (target '((d (a b)) (a b) x (a b))))
           (equal (brief (diff (collide-all (tree base)) (collide-all (tree target))))
                  (diff-brief base target))))
  (check "the same trees give the same script every time"
         (let ((base '(1 (2 3) (4 (5 6)) 7))
               (target '((4 (5 6)) 1 (2 3 8) 9)))
           (equal (script-to-sexp (diff (tree base) (tree target)))
                  (script-to-sexp (diff (tree base) (tree target))))))
  ;; The exact tree edit distance.
  (check "tree edit distance: the example of Zhang and Shasha's paper is 2"
         ;; f(d(a c(b)) e) and f(c(d(a b)) e), with a label as the head of
         ;; each list: the lists count as nodes too, so each tree has 8
         ;; nodes here and the answer counts the lists the two moves of
         ;; the paper bring.
         (equal (list (tree-edit-distance (tree '(f (d a (c b)) e)) (tree '(f (c (d a b)) e)))
                      (tree-edit-distance (tree 'f) (tree 'f))
                      (tree-edit-distance (tree 'f) (tree 'g))
                      (tree-edit-distance (tree '()) (tree '(a b c)))
                      (tree-edit-distance (tree '(a b c)) (tree '())))
                '(4 0 1 3 3)))
  (check "tree edit distance: a rename costs 1 and an equal tree costs nothing"
         (equal (list (tree-edit-distance (tree '(a (b c) d)) (tree '(a (b c) d)))
                      (tree-edit-distance (tree '(a (b c) d)) (tree '(a (b x) d)))
                      (tree-edit-distance (tree '(a (b c) d)) (tree '(a b c d))))
                '(0 1 1)))
  ;; Similarity.
  (check "similarity: equal trees give 1, trees with nothing in common give 0"
         (equal (list (similarity (tree '(a (b c))) (tree '(a (b c))))
                      (similarity (tree 'a) (tree 'b))
                      (similarity (tree '(1 2)) (tree #(3 4))))
                '(1 0 0)))
  (check "similarity: the Dice coefficient of the subtrees, as a rational"
         (equal (list (similarity (tree '(f 1 2 3)) (tree '(f 1 2 4)))
                      (similarity (tree '(a a)) (tree '(a b)))
                      (similarity (tree '(a (b c))) (tree '(b c))))
                '(3/5 1/3 3/4)))
  (check "similarity is the same both ways"
         (= (similarity (tree '(1 (2 3) 4)) (tree '((2 3) 5)))
            (similarity (tree '((2 3) 5)) (tree '(1 (2 3) 4)))))
  ;; Levels.
  (check "equivalent-p: level 1 is node-equal, so layout does not count"
         (equal (list (equivalent-p (tree '(a "b")) (tree '(a "b")))
                      (equivalent-p (tree '(a b)) (tree '(a c)))
                      (equivalent-p (make-node :symbol :label 'a :trivia '(" ") :source-range '(0 . 1))
                                    (make-node :symbol :label 'a))
                      (equivalent-p (tree '(a)) (tree '(a)) :level 1))
                '(t nil t t)))
  (check "a level with no method is a type error, in equivalent-p and diff"
         (equal (list (type-error-datum-of (lambda () (equivalent-p (tree 'a) (tree 'a) :level 2)))
                      (type-error-datum-of (lambda () (level-equal-p :none (tree 'a) (tree 'a))))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'a) :level 2)))
                      ;; Even when the roots would never be compared.
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree "b") :level 2))))
                '(2 :none 2 2)))
  (check "a level is a method on level-equal-p, and diff and equivalent-p use it"
         (let ((script (diff (tree '(a (b) c)) (tree '(x (y) z)) :level :probe-kind)))
           (equal (list (equivalent-p (tree '(a b)) (tree '(c)) :level :probe-kind)
                        (equivalent-p (tree '(a b)) (tree "c") :level :probe-kind)
                        (regions-of script)
                        (length (script-edits script))
                        (provenance-level (region-provenance (first (script-regions script)))))
                  '(t nil ((() ())) 0 :probe-kind)))))

;;;; tests/edits.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of edit scripts: what DIFF gives, APPLY-EDITS, INVERT,
;;;; EDITS-OVERLAP-P, and printing a script and reading it back.

(in-package #:cl-structural-diff/tests)

;;; What DIFF gives.

(define-group edit-scripts
  (check "a diff is an edit script of edits and equal regions"
         (let ((script (diff (tree '(a b c)) (tree '(a x c)))))
           (equal (list (typep script 'edit-script)
                        (every (lambda (edit) (typep edit 'edit)) (script-edits script))
                        (every (lambda (region) (typep region 'equal-region))
                               (script-regions script)))
                  '(t t t))))
  (check "an edit has a kind, a path, a place, a tree, a shape and a provenance"
         (let ((edit (first (script-edits (diff (tree '(a b)) (tree '(a b c)))))))
           (equal (list (edit-kind edit) (edit-path edit) (edit-place edit)
                        (object-from-node (edit-tree edit)) (edit-shape edit)
                        (typep (edit-provenance edit) 'provenance))
                  '(:insert () (:at () 2) c nil t))))
  (check "the equal regions are the largest subtrees that are the same in both"
         (equal (list (mapcar (lambda (region)
                                (list (region-base-path region) (region-target-path region)))
                              (script-regions (diff (tree '(a b c)) (tree '(a x c)))))
                      (regions-of (diff (tree '((p q) r)) (tree '(s (p q))))))
                '((((0) (0)) ((2) (2)))
                  (((0) (1))))))
  (check "equal trees give no edits and one region, the root"
         (let ((script (diff (tree '(a (b c))) (tree '(a (b c))))))
           (equal (list (script-edits script) (regions-of script))
                  '(() ((() ()))))))
  (check "a region whose trivia differ says that its layout changed, and is no edit"
         (let* ((base (make-node :list :children (list (make-node :symbol :label 'a :trivia '(" "))
                                                       (make-node :symbol :label 'b))))
                (target (make-node :list :children (list (make-node :symbol :label 'a :trivia '("  "))
                                                         (make-node :symbol :label 'b))))
                (script (diff base target)))
           (equal (list (script-edits script)
                        (mapcar #'region-layout-changed-p (script-regions script))
                        (mapcar #'region-layout-changed-p (script-regions (diff base base))))
                  '(() (t) (nil)))))
  (check "every edit and region records the definition, the granularity and the level"
         (let ((script (diff (tree '(a b)) (tree '(a c)) :definition :mine)))
           (every (lambda (provenance)
                    (equal (list (provenance-definition provenance)
                                 (provenance-granularity provenance)
                                 (provenance-level provenance)
                                 (provenance-fallback provenance))
                           '(:mine :node 1 nil)))
                  (append (mapcar #'edit-provenance (script-edits script))
                          (mapcar #'region-provenance (script-regions script))))))
  (check "the provenance of a replace over the budget names the fallback"
         (equal (mapcar (lambda (edit) (provenance-fallback (edit-provenance edit)))
                        (script-edits (diff (tree '((f 1 2 3))) (tree '((f 1 2 4)))
                                            :budget 0 :threshold 4/5)))
                '(:over-budget)))
  (check "diff checks its arguments: a type error names the one that is wrong"
         (equal (list (type-error-datum-of (lambda () (diff 'a (tree 'b))))
                      (type-error-datum-of (lambda () (diff (tree 'a) "b")))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :min-size 0)))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :threshold 3/2)))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :threshold -1)))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :budget -1)))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :min-size 1
                                                                                :threshold 0
                                                                                :budget 0))))
                '(a "b" 0 3/2 -1 -1 :none))))

;;; APPLY-EDITS.

(define-group applying-edits
  (check "each kind of edit does what it says"
         (equal (list (applied '(a b c) (hand-script '(:delete (1) nil nil)))
                      (applied '(a b c) (hand-script '(:insert () (:at () 3) d)))
                      (applied '(a b c) (hand-script '(:move (0) (:at () 3) nil)))
                      (applied '(a (b c)) (hand-script '(:replace (1 0) nil z)))
                      (applied '(a b c) (hand-script '(:replace () nil (z)))))
                '((a c) (a b c d) (b c a) (a (z c)) (z))))
  (check "edits that land in one gap land in the order of the script"
         (equal (list (applied '(a b) (hand-script '(:insert () (:at () 1) x)
                                                   '(:insert () (:at () 1) y)))
                      (applied '(a b) (hand-script '(:insert () (:at () 1) y)
                                                   '(:insert () (:at () 1) x))))
                '((a x y b) (a y x b))))
  (check "every path is a path of the base, whatever comes before it"
         (equal (applied '(a b c d) (hand-script '(:delete (0) nil nil)
                                                 '(:delete (1) nil nil)
                                                 '(:replace (3) nil z)))
                '(c z)))
  (check "a move lands inside an insert, and where the insert would be without it"
         (let ((script (hand-script '(:insert () (:at () 1) (k))
                                    '(:move (0) (:in 0 () 1) nil))))
           (equal (list (applied '(a (b c)) script)
                        (applied '(a (b c)) (rest (script-edits script))))
                  '(((k a) (b c)) (a (b c))))))
  (check "a move takes its subtree out of a node that is deleted"
         (equal (applied '(a (b (c d)) e) (hand-script '(:delete (1) nil nil)
                                                       '(:move (1 1) (:at () 3) nil)))
                '(a e (c d))))
  (check "an edit list and an empty script leave the tree as it is"
         (equal (list (applied '(a b) '())
                      (applied '(a b) (diff (tree '(x)) (tree '(x)))))
                '((a b) (a b))))
  (check "the base is not changed, and what stays is shared"
         (let* ((base (tree '((x y) (p q) z)))
                (new (apply-edits base (hand-script '(:replace (2) nil w)))))
           (equal (list (object-from-node base) (object-from-node new)
                        (eq (aref (node-children base) 0) (aref (node-children new) 0)))
                  '(((x y) (p q) z) ((x y) (p q) w) t))))
  (check "a path that leads nowhere is an edit error"
         (equal (list (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b)) (hand-script '(:delete (5) nil nil)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b)) (hand-script '(:move (0 0) (:at () 0) nil)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b)) (hand-script '(:insert () (:at (7) 0) x)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b))
                                               (hand-script '(:insert () (:at () 0) (k))
                                                            '(:move (1) (:in 0 (3) 0) nil))))))
                '(:no-such-node :no-such-node :no-such-node :no-such-node)))
  (check "a gap out of range is an edit error"
         (equal (list (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b)) (hand-script '(:insert () (:at () 3) x)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b))
                                               (hand-script '(:insert () (:at () 0) (k))
                                                            '(:move (1) (:in 0 () 2) nil))))))
                '(:out-of-range :out-of-range)))
  (check "two edits on one node, or one edit given twice, is an edit error"
         (let ((script (hand-script '(:delete (1) nil nil))))
           (equal (list (edit-error-reason-of
                         (lambda () (apply-edits (tree '(a b))
                                                 (hand-script '(:delete (1) nil nil)
                                                              '(:replace (1) nil c)))))
                        (edit-error-reason-of
                         (lambda () (apply-edits (tree '(a b))
                                                 (append (script-edits script)
                                                         (script-edits script))))))
                  '(:twice :twice))))
  (check "an edit on the root other than a replace is an edit error"
         (equal (list (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b)) (hand-script '(:delete () nil nil)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b)) (hand-script '(:move () (:at () 0) nil))))))
                '(:root :root)))
  (check "an edit on or into what is deleted or replaced is an edit error"
         (equal (list (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a (b c)))
                                               (hand-script '(:delete (1) nil nil)
                                                            '(:replace (1 0) nil z)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a (b c)))
                                               (hand-script '(:replace (1) nil z)
                                                            '(:move (1 0) (:at () 0) nil)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a (b c)))
                                               (hand-script '(:delete (1) nil nil)
                                                            '(:insert () (:at (1) 0) z))))))
                '(:inside-removed :inside-removed :inside-removed)))
  (check "a move into itself, or two moves into each other, is an edit error"
         (equal (list (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a (b c)))
                                               (hand-script '(:move (1) (:at (1) 0) nil)))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a (b) (c)))
                                               (hand-script '(:move (1) (:at (2) 0) nil)
                                                            '(:move (2) (:at (1) 0) nil))))))
                '(:cycle :cycle)))
  (check "a place that is not a place, or an insert inside an insert, is malformed"
         (equal (list (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b))
                                               (sexp-to-script
                                                '(:edit-script
                                                  ((:delete (0) nil nil nil (:provenance nil :node 1 nil))
                                                   (:move (1) (:in 0 () 0) nil nil
                                                    (:provenance nil :node 1 nil)))
                                                  ())))))
                      (edit-error-reason-of
                       (lambda () (apply-edits (tree '(a b))
                                               (hand-script '(:insert () (:at () 0) (k))
                                                            '(:insert () (:in 0 () 0) z))))))
                '(:malformed :malformed)))
  (check "an edit changed by hand into one that makes no sense is an edit error"
         (flet ((altered (edits change)
                  ;; The reason APPLY-EDITS gives on (a b) for EDITS, as
                  ;; HAND-SCRIPT reads them, after CHANGE is called on
                  ;; the list of them.
                  (let ((edits (script-edits (apply #'hand-script edits))))
                    (funcall change edits)
                    (edit-error-reason-of (lambda () (apply-edits (tree '(a b)) edits))))))
           (let ((delete '((:delete (0) nil nil)))
                 (insert '((:insert () (:at () 0) x)))
                 (into '((:insert () (:at () 0) (k)) (:move (1) (:in 0 () 0) nil)))
                 (two '((:insert () (:at () 0) (k)) (:insert () (:at () 0) (j))
                        (:move (1) (:in 1 () 0) nil)))
                 (beside '((:delete (0) nil nil) (:move (1) (:at () 0) nil))))
             (equal (list (altered delete (lambda (e) (setf (edit-kind (first e)) :frob)))
                          (altered insert (lambda (e) (setf (edit-tree (first e)) 5)))
                          (altered delete (lambda (e) (setf (edit-path (first e)) 5)))
                          (altered delete (lambda (e) (setf (edit-path (first e)) '(:x))))
                          (altered insert (lambda (e) (setf (edit-place (first e)) '(:at () :x))))
                          (altered insert (lambda (e) (setf (edit-place (first e)) '(:at 5 0))))
                          (altered into (lambda (e) (setf (edit-place (second e)) '(:in 7 () 0))))
                          (altered into (lambda (e) (setf (edit-place (second e))
                                                          (list :in (first e) 5 0))))
                          (altered into (lambda (e) (setf (edit-place (second e))
                                                          (list :in (first e) '(:x) 0))))
                          (altered into (lambda (e) (setf (edit-place (second e))
                                                          (list :in (first e) '() :x))))
                          (altered insert (lambda (e) (setf (edit-place (first e)) '(:at () 0 0))))
                          (altered beside (lambda (e) (setf (edit-place (second e))
                                                            (list :in (first e) '() 0))))
                          (altered two (lambda (e) (setf (edit-place (second e))
                                                         (list :in (first e) '() 0)))))
                    '(:malformed :malformed :no-such-node :no-such-node :out-of-range
                      :malformed :malformed :malformed :no-such-node :out-of-range
                      :malformed :malformed :malformed)))))
  (check "apply-edits checks the types of its arguments"
         (equal (list (type-error-datum-of (lambda () (apply-edits '(a) '())))
                      (type-error-datum-of (lambda () (apply-edits (tree '(a)) '(1 2))))
                      (type-error-datum-of (lambda () (apply-edits (tree '(a)) :script))))
                '((a) (1 2) :script))))

;;; INVERT.

(define-group inverting
  (check "the inverse of a diff makes the target back into the base"
         (let* ((base (tree '(defun f (x) (+ x 1))))
                (target (tree '(defun g (x y) (* (+ x 1) y))))
                (script (diff base target)))
           (node-equal (apply-edits target (invert script base)) base)))
  (check "the inverse of a script made by hand undoes it"
         (let* ((base (tree '(a (b c) d)))
                (script (hand-script '(:insert () (:at () 0) (k))
                                     '(:move (2) (:in 0 () 0) nil)
                                     '(:delete (1) nil nil)))
                (target (apply-edits base script)))
           (equal (list (object-from-node target)
                        (object-from-node (apply-edits target (invert script base))))
                  '(((d k) a) (a (b c) d)))))
  (check "the inverse keeps the definition and the level"
         (let* ((script (diff (tree '(a b)) (tree '(a c)) :definition :mine))
                (inverse (invert script (tree '(a b)))))
           (every (lambda (edit)
                    (equal (list (provenance-definition (edit-provenance edit))
                                 (provenance-level (edit-provenance edit)))
                           '(:mine 1)))
                  (script-edits inverse))))
  (check "the inverse of no edits is no edits"
         (let ((empty (diff (tree '(a)) (tree '(a)) :definition :mine)))
           (equal (list (script-edits (invert empty (tree '(a))))
                        (script-edits (invert '() (tree '(a))))
                        (mapcar (lambda (region) (provenance-definition (region-provenance region)))
                                (script-regions (invert empty (tree '(a))))))
                  '(() () (:mine)))))
  (check "invert checks its arguments as apply-edits does"
         (equal (list (type-error-datum-of (lambda () (invert '() 'a)))
                      (edit-error-reason-of
                       (lambda () (invert (hand-script '(:delete (5) nil nil)) (tree '(a))))))
                '(a :no-such-node))))

;;; EDITS-OVERLAP-P.

(define-group overlapping
  (flet ((overlap (&rest edits)
           (let ((edits (script-edits (apply #'hand-script edits))))
             (edits-overlap-p (first edits) (second edits)))))
    (check "edits on different nodes don't overlap"
           (equal (list (overlap '(:delete (0) nil nil) '(:delete (1) nil nil))
                        (overlap '(:insert () (:at () 0) x) '(:move (1) (:at () 2) nil))
                        (overlap '(:replace (0) nil x) '(:insert () (:at () 1) y)))
                  '(nil nil nil)))
    (check "two edits on one node overlap"
           (equal (list (overlap '(:delete (1) nil nil) '(:replace (1) nil x))
                        (overlap '(:move (1) (:at () 0) nil) '(:delete (1) nil nil)))
                  '(t t)))
    (check "an edit on or into a node that is deleted or replaced overlaps, either way round"
           (equal (list (overlap '(:delete (1) nil nil) '(:replace (1 0) nil x))
                        (overlap '(:replace (1 0) nil x) '(:delete (1) nil nil))
                        (overlap '(:insert () (:at (1) 0) x) '(:replace (1) nil y))
                        (overlap '(:replace (1) nil y) '(:move (1 0) (:at () 0) nil)))
                  '(t t t t)))
    (check "a move out of a node that is deleted does not overlap"
           (equal (overlap '(:move (1 0) (:at () 0) nil) '(:delete (1) nil nil)) nil))
    (check "a move into an insert overlaps the insert"
           (overlap '(:insert () (:at () 0) (k)) '(:move (1) (:in 0 () 0) nil)))
    (check "edits-overlap-p is a type error on what is not an edit"
           (equal (list (type-error-datum-of (lambda () (edits-overlap-p :a :b)))
                        (type-error-datum-of
                         (lambda () (edits-overlap-p (first (script-edits
                                                             (hand-script '(:delete (0) nil nil))))
                                                     :b))))
                  '(:a :b)))))

;;; Printing and reading.

(define-group printing-scripts
  (check "a script prints as plain data"
         (equal (script-to-sexp (diff (tree '(a b)) (tree '(a c)) :definition :mine))
                '(:edit-script
                  ((:replace (1) nil (:node :symbol c ()) nil (:provenance :mine :node 1 nil)))
                  ((:region (0) (0) nil (:provenance :mine :node 1 nil))))))
  (check "an insert that a move lands in is written as its position"
         (equal (mapcar #'third (second (script-to-sexp (diff (tree '(x a b y)) (tree '(x (a b) y))))))
                '((:at () 1) (:in 0 () 0) (:in 0 () 0))))
  (check "the source range and the trivia of a node are printed when they are there"
         (equal (node-to-sexp (make-node :symbol :label 'a :source-range '(3 4) :trivia '(" ")))
                '(:node :symbol a () :source-range (3 4) :trivia (" "))))
  (check "the printed script reads back under standard I/O syntax"
         (let ((sexp (script-to-sexp (diff (tree '(a "b" #\c 1/2)) (tree '(a "d" #\c 1/2 :k))))))
           (equal (with-standard-io-syntax
                    (let ((*package* (find-package '#:cl-structural-diff/tests)))
                      (read-from-string (prin1-to-string sexp))))
                  sexp)))
  (check "a script read back prints the same and applies the same"
         (let* ((base (tree '(defun f (x) (+ x 1))))
                (target (tree '(defun f (x y) (+ x (* y 2)))))
                (script (diff base target))
                (again (sexp-to-script (script-to-sexp script))))
           (equal (list (equal (script-to-sexp again) (script-to-sexp script))
                        (node-equal (apply-edits base again) target))
                  '(t t))))
  (check "what does not print readably is a type error"
         (let ((symbol (make-symbol "G"))
               (test #'eq))
           (equal (list (type-error-datum-of
                         (lambda () (script-to-sexp (diff (tree '(a)) (tree (list symbol))))))
                        (type-error-datum-of (lambda () (script-to-sexp '())))
                        (type-error-datum-of
                         (lambda () (node-to-sexp (make-node :symbol :label 'a :label-test test)))))
                  (list symbol '() test))))
  (check "a form of another shape is an edit error that names the part that is wrong"
         (let ((good '(:provenance nil :node 1 nil)))
           (flet ((wrong (form)
                    (handler-case (progn (sexp-to-script form) :none)
                      (edit-error (condition)
                        (list (edit-error-reason condition) (edit-error-edit condition))))))
             (equal (list (wrong '(:script () ()))
                          (wrong `(:edit-script ((:frob (0) nil nil nil ,good)) ()))
                          (wrong `(:edit-script ((:insert (0) (:at () 0) (:node :symbol a ()) nil ,good)) ()))
                          (wrong `(:edit-script ((:delete (0) nil nil :twist ,good)) ()))
                          (wrong `(:edit-script ((:delete (0) nil nil nil (:provenance))) ()))
                          (wrong `(:edit-script ((:insert () (:at () 0) (:leaf a) nil ,good)) ()))
                          (wrong `(:edit-script ((:insert () (:at () 0) (:node :symbol) nil ,good)) ()))
                          (wrong `(:edit-script ((:insert () (:near 0) (:node :symbol a ()) nil ,good)) ()))
                          (wrong `(:edit-script ((:move (0) (:in 5 () 0) nil nil ,good)) ()))
                          (wrong `(:edit-script () ((:region (0) nil))))
                          (wrong 42)
                          (wrong `(:edit-script ((:delete 5 nil nil nil ,good)) ()))
                          (wrong `(:edit-script ((:insert () (:at () 0) 5 nil ,good)) ()))
                          (wrong `(:edit-script ((:insert () (:at 5 0) (:node :symbol a ()) nil ,good)) ()))
                          (wrong `(:edit-script ((:insert () (:at () -1) (:node :symbol a ()) nil ,good)) ()))
                          (wrong `(:edit-script ((:move (0) (:in 0 5 0) nil nil ,good)) ()))
                          (wrong `(:edit-script ((:move (0) (:in 0 () -1) nil nil ,good)) ()))
                          (wrong `(:edit-script () ((:region 5 (0) nil ,good))))
                          (wrong `(:edit-script () ((:region (0) 5 nil ,good))))
                          (wrong `(:edit-script ((:insert () (:on () 0) (:node :symbol a ()) nil ,good)) ()))
                          (wrong `(:edit-script ((:insert () (:at () 0 0) (:node :symbol a ()) nil ,good)) ()))
                          (wrong `(:edit-script () ((:area (0) (0) nil ,good)))))
                    `((:malformed (:script () ()))
                      (:malformed (:frob (0) nil nil nil ,good))
                      (:malformed (:insert (0) (:at () 0) (:node :symbol a ()) nil ,good))
                      (:malformed (:delete (0) nil nil :twist ,good))
                      (:malformed (:provenance))
                      (:malformed (:leaf a))
                      (:malformed (:node :symbol))
                      (:malformed (:near 0))
                      (:malformed (:in 5 () 0))
                      (:malformed (:region (0) nil))
                      (:malformed 42)
                      (:malformed (:delete 5 nil nil nil ,good))
                      (:malformed 5)
                      (:malformed (:at 5 0))
                      (:malformed (:at () -1))
                      (:malformed (:in 0 5 0))
                      (:malformed (:in 0 () -1))
                      (:malformed (:region 5 (0) nil ,good))
                      (:malformed (:region (0) 5 nil ,good))
                      (:malformed (:on () 0))
                      (:malformed (:at () 0 0))
                      (:malformed (:area (0) (0) nil ,good)))))))
  (check "a region read back says whether its layout changed, as T or NIL"
         (equal (mapcar #'region-layout-changed-p
                        (script-regions
                         (sexp-to-script '(:edit-script ()
                                           ((:region () () 7 (:provenance nil :node 1 nil))
                                            (:region () () nil (:provenance nil :node 1 nil)))))))
                '(t nil)))
  (check "a label that does not print readably, wherever it is in a list, is a type error"
         (let* ((symbol (make-symbol "G"))
                (labels (list (list symbol) (list 'a symbol) (cons 'a symbol) (vector 1))))
           (equal (mapcar (lambda (label)
                            (type-error-datum-of
                             (lambda () (node-to-sexp (make-node :object :label label)))))
                          labels)
                  labels)))
  (check "a script whose move lands in an insert that is not in it can't be printed"
         (let ((script (hand-script '(:insert () (:at () 0) (k)) '(:move (1) (:in 0 () 0) nil))))
           (setf (script-edits script) (rest (script-edits script)))
           (eq (edit-error-reason-of (lambda () (script-to-sexp script)))
               :malformed))))

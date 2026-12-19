;;;; tests/merge.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of MERGE-SCRIPTS, MERGE-TREES and MERGE-SOURCE,
;;;; with the conflicts and their restarts, the merge of lines, the
;;;; properties of a merge as seeded trials, and GIT-MERGE, the command git
;;;; calls as a merge driver, on files under .scratch/.  The tool
;;;; tests/tools/git-check.lisp runs the driver under real git.

(in-package #:cl-structural-diff/tests)

;;; Helpers.

(defun merged (base ours theirs)
  "Two values: the object MERGE-SCRIPTS makes of the object BASE with the
scripts OURS and THEIRS, and the kinds of the conflicts no handler
resolved."
  (multiple-value-bind (script conflicts) (merge-scripts (tree base) ours theirs)
    (values (applied base script) (mapcar #'conflict-kind conflicts))))

(defun merged-trees (base ours theirs &rest keys)
  "Like MERGED, for MERGE-TREES of the objects BASE, OURS and THEIRS."
  (multiple-value-bind (result conflicts) (apply #'merge-trees (tree base) (tree ours) (tree theirs) keys)
    (values (object-from-node result) (mapcar #'conflict-kind conflicts))))

(defun resolving (restart &rest arguments)
  "A handler of MERGE-CONFLICT that invokes RESTART with ARGUMENTS."
  (lambda (condition)
    (apply #'invoke-restart (find-restart restart condition) arguments)))

(defun merged-text (base ours theirs &rest keys)
  "Two values: the text MERGE-SOURCE makes of BASE, OURS and THEIRS with
KEYS, and how many places hold conflict markers."
  (multiple-value-bind (text conflicts count) (apply #'merge-source base ours theirs keys)
    (declare (ignore conflicts))
    (values text count)))

(defun merge-fallbacks (base ours theirs)
  "The reasons of the DIFF-FALLBACK signals MERGE-SOURCE makes for a merge
of lines."
  (let ((reasons '()))
    (handler-bind ((diff-fallback (lambda (condition)
                                    (when (eq (diff-fallback-to condition) :lines)
                                      (push (diff-fallback-reason condition) reasons)))))
      (merge-source base ours theirs))
    (nreverse reasons)))

(defun last-conflict (base ours theirs)
  "The last conflict MERGE-SCRIPTS signals for the object BASE and the
scripts OURS and THEIRS, as a list of its kind and the kinds of the edits
of each side."
  (let ((conflict nil))
    (handler-bind ((merge-conflict (lambda (c) (setf conflict (merge-conflict-conflict c)))))
      (merge-scripts (tree base) ours theirs))
    (list (conflict-kind conflict)
          (mapcar #'edit-kind (conflict-ours conflict))
          (mapcar #'edit-kind (conflict-theirs conflict)))))

(defun fallback-of (base ours theirs &optional ours-fallback theirs-fallback)
  "What LINE-FALLBACK makes of a conflict between two replaces of the first
form of the text BASE: one with the first form of OURS, made with the
fallback OURS-FALLBACK, and one with that of THEIRS, made with
THEIRS-FALLBACK.  A list of the text of the new form and the reason of
the fallback, or NIL when there is no fallback."
  (let ((*merge-base* (read-source base)))
    (flet ((replace-with (text fallback)
             (script-edits
              (sexp-to-script
               (list :edit-script
                     (list (list :replace '(0) nil
                                 (node-to-sexp (aref (node-children (read-source text)) 0))
                                 nil (list :provenance :common-lisp :node 1 fallback)))
                     '())))))
      (let ((result (line-fallback (make-conflict :overlap (replace-with ours ours-fallback)
                                                  (replace-with theirs theirs-fallback)))))
        (and result
             (list (write-source (edit-tree (first result)))
                   (provenance-fallback (edit-provenance (first result)))))))))

(defun independent-halves (rng edits)
  "Two lists of edits from EDITS, the edits of one script, that touch no
node in common.  First EDITS are taken in order, each but those that
overlap one taken before.  Then each goes to one list or the other at
random, and is left out when it touches what the other list touches: a
node it acts on is, or is above or below, one the other acts on; it lands
inside a node the other acts on; or both land in one gap.  It is written
without branches of its own, so that the coverage of the tests does not
hang on what the trials draw."
  (let ((taken '())
        (halves (list '() '())))
    (dolist (edit edits)
      (unless (some (lambda (other) (edits-overlap-p edit other)) taken)
        (push edit taken)))
    (labels ((sources (edit)
               (mapcar #'edit-path (remove :insert (list edit) :key #'edit-kind)))
             (landings (edit)
               (remove-if-not (lambda (kind) (member kind '(:insert :move))) (list edit)
                              :key #'edit-kind))
             (prefix-p (a b)
               (member (mismatch a b) (list nil (length a))))
             (touch-p (a b)
               (some #'identity
                     (list (some (lambda (x)
                                   (some (lambda (y) (some #'identity (list (prefix-p x y) (prefix-p y x))))
                                         (sources b)))
                                 (sources a))
                           (some (lambda (l) (some (lambda (y) (prefix-p y (edit-landing l))) (sources b)))
                                 (landings a))
                           (some (lambda (l) (some (lambda (x) (prefix-p x (edit-landing l))) (sources a)))
                                 (landings b))
                           (some (lambda (l) (some (lambda (m) (equal (edit-place l) (edit-place m)))
                                                   (landings b)))
                                 (landings a))))))
      (dolist (edit (reverse taken))
        (let ((side (rng-below rng 2)))
          (when (notany (lambda (other) (touch-p edit other)) (nth (- 1 side) halves))
            (push edit (nth side halves)))))
      (values (reverse (first halves)) (reverse (second halves))))))

(defun in-script-order (edits script)
  "EDITS in the order SCRIPT has them."
  (remove-if-not (lambda (edit) (member edit edits)) (script-edits script)))

;;; MERGE-SCRIPTS.

(define-group merge-scripts
  (check "edits of different nodes are all taken, with no conflict"
         (equal (multiple-value-list
                 (merged '(a b c d)
                         (hand-script '(:replace (1) nil x))
                         (hand-script '(:replace (3) nil y) '(:insert () (:at () 0) z))))
                '((z a x c y) nil)))
  (check "an edit both sides made the same way is taken once"
         (equal (multiple-value-list
                 (merged '(a b c)
                         (hand-script '(:replace (1) nil x) '(:delete (2) nil nil))
                         (hand-script '(:delete (2) nil nil) '(:replace (1) nil x))))
                '((a x) nil)))
  (check "two sides that land the same things in one gap, in the same order, land them once"
         (equal (multiple-value-list
                 (merged '(a b)
                         (hand-script '(:insert () (:at () 1) x) '(:insert () (:at () 1) y))
                         (hand-script '(:insert () (:at () 1) x) '(:insert () (:at () 1) y))))
                '((a x y b) nil)))
  (check "a move into an insert both sides made is taken once too"
         (equal (multiple-value-list
                 (merged '(a b c)
                         (hand-script '(:insert () (:at () 0) (w)) '(:move (1) (:in 0 () 0) nil))
                         (hand-script '(:insert () (:at () 0) (w)) '(:move (1) (:in 0 () 0) nil))))
                '(((b w) a c) nil)))
  (check "different moves into an insert both sides made conflict, and the insert is taken"
         (equal (multiple-value-list
                 (merged '(a b c)
                         (hand-script '(:insert () (:at () 0) (w)) '(:move (1) (:in 0 () 0) nil))
                         (hand-script '(:insert () (:at () 0) (w)) '(:move (2) (:in 0 () 0) nil))))
                '(((w) a b c) (:same-gap))))
  (check "two edits of one node conflict, and the base stays there"
         (equal (multiple-value-list
                 (merged '(a b c)
                         (hand-script '(:replace (1) nil x) '(:replace (0) nil p))
                         (hand-script '(:replace (1) nil y) '(:replace (2) nil q))))
                '((p b q) (:overlap))))
  (check "two different landings in one gap conflict as :same-gap"
         (equal (multiple-value-list
                 (merged '(a b)
                         (hand-script '(:insert () (:at () 1) x))
                         (hand-script '(:insert () (:at () 1) y) '(:move (0) (:at () 2) nil))))
                '((b a) (:same-gap))))
  (check "an edit under a node the other side deletes conflicts, and so does a move out of it"
         (equal (list (nth-value 1 (merged '(a (b c) d)
                                           (hand-script '(:delete (1) nil nil))
                                           (hand-script '(:replace (1 0) nil x))))
                      (nth-value 1 (merged '(a (b c) d)
                                           (hand-script '(:delete (1) nil nil))
                                           (hand-script '(:move (1 1) (:at () 0) nil))))
                      (nth-value 1 (merged '(a (b c) d)
                                           (hand-script '(:replace (1) nil z))
                                           (hand-script '(:insert () (:at (1) 2) x)))))
                '((:overlap) (:overlap) (:overlap))))
  (check "an edit under a node the other side moves is taken, and goes with the move"
         (equal (multiple-value-list
                 (merged '(a (b c) d)
                         (hand-script '(:move (1) (:at () 3) nil))
                         (hand-script '(:replace (1 0) nil x) '(:insert () (:at (1) 2) y))))
                '((a d (x c y)) nil)))
  (check "an edit under a node its own side moves goes with the move only when the other side deletes above it"
         (let ((conflict nil))
           (handler-bind ((merge-conflict (lambda (c) (setf conflict (merge-conflict-conflict c)))))
             (merge-scripts (tree '(a (b (c d)) e))
                            (hand-script '(:move (1 1) (:at () 0) nil) '(:replace (1 1 0) nil x))
                            (hand-script '(:delete (1) nil nil))))
           (equal (list (sort (mapcar #'edit-kind (conflict-ours conflict)) #'string<)
                        (multiple-value-list
                         (merged '(a (b (c d)) e)
                                 (hand-script '(:move (1) (:at () 0) nil) '(:replace (1 0) nil x))
                                 (hand-script '(:replace (1 0) nil y)))))
                  '((:move :replace) (((b (c d)) a e) (:overlap))))))
  (check "a move out of a node both sides delete is taken"
         (equal (multiple-value-list
                 (merged '(a (b c) d)
                         (hand-script '(:delete (1) nil nil) '(:move (1 0) (:at () 3) nil))
                         (hand-script '(:delete (1) nil nil))))
                '((a d b) nil)))
  (check "moves out of a node both sides delete, one on each side, are both taken"
         (equal (multiple-value-list
                 (merged '(a (b c) d)
                         (hand-script '(:delete (1) nil nil) '(:move (1 0) (:at () 3) nil))
                         (hand-script '(:delete (1) nil nil) '(:move (1 1) (:at () 0) nil))))
                '((c a d b) nil)))
  (check "an edit under a node the other side moves out of a node it deletes is taken"
         (equal (multiple-value-list
                 (merged '(a (p (x 1)) d)
                         (hand-script '(:replace (1 1 1) nil 2))
                         (hand-script '(:delete (1) nil nil) '(:move (1 1) (:at () 3) nil))))
                '((a d (x 2)) nil)))
  (check "a move out of a node its own side deletes is in the delete's conflict"
         (equal (last-conflict '(a (p x y) d)
                                (hand-script '(:delete (1) nil nil) '(:move (1 1) (:at () 0) nil))
                                (hand-script '(:replace (1 2) nil z)))
                '(:overlap (:delete :move) (:replace))))
  (check "a replace of the whole tree conflicts with any edit under it"
         (equal (multiple-value-list
                 (merged '(a (b c)) (hand-script '(:replace () nil x)) (hand-script '(:replace (1 0) nil y))))
                '((a (b c)) (:overlap))))
  (check "two sides that land in one gap, one landing more, conflict"
         (equal (multiple-value-list
                 (merged '(a c)
                         (hand-script '(:insert () (:at () 1) x))
                         (hand-script '(:insert () (:at () 1) x) '(:insert () (:at () 1) y))))
                '((a c) (:same-gap))))
  (check "a move into an insert both sides made, by one side only, is taken"
         (equal (multiple-value-list
                 (merged '(a b c)
                         (hand-script '(:insert () (:at () 0) (w)))
                         (hand-script '(:insert () (:at () 0) (w)) '(:move (1) (:in 0 () 0) nil))))
                '(((b w) a c) nil)))
  (check "two moves of one node conflict"
         (equal (nth-value 1 (merged '(a b c)
                                     (hand-script '(:move (0) (:at () 3) nil))
                                     (hand-script '(:move (0) (:at () 2) nil))))
                '(:overlap)))
  (check "two moves that each land inside what the other moves conflict"
         (equal (multiple-value-list
                 (merged '((p) (q))
                         (hand-script '(:move (0) (:at (1) 1) nil))
                         (hand-script '(:move (1) (:at (0) 1) nil))))
                '(((p) (q)) (:overlap))))
  (check "new layout and a move of the same node don't conflict"
         (let ((base (read-source "(x (a) (b))")))
           (multiple-value-bind (script conflicts)
               (merge-scripts base
                              (diff-source base "(x (b) (a))")
                              (diff-source base (format nil "(x (a)~%   (b))")))
             (equal (list (patch-source base script) conflicts)
                    (list (format nil "(x~%   (b) (a))") nil)))))
  (check "an edit that goes with one in a conflict is in the conflict too"
         (let ((conflict nil))
           (handler-bind ((merge-conflict (lambda (c) (setf conflict (merge-conflict-conflict c)))))
             (merge-scripts (tree '(a b c))
                            (hand-script '(:insert () (:at () 0) (w)) '(:move (1) (:in 0 () 0) nil))
                            (hand-script '(:delete (1) nil nil))))
           (equal (list (conflict-kind conflict)
                        (mapcar #'edit-kind (conflict-ours conflict))
                        (mapcar #'edit-kind (conflict-theirs conflict)))
                  '(:overlap (:insert :move) (:delete)))))
  (check "a conflict both in one gap and of one node is of kind :overlap"
         (equal (list (last-conflict '(a b c)
                                      (hand-script '(:move (0) (:at () 3) nil))
                                      (hand-script '(:insert () (:at () 3) y) '(:replace (0) nil z)))
                      (last-conflict '(a b c)
                                      (hand-script '(:insert () (:at () 3) y) '(:replace (0) nil z))
                                      (hand-script '(:move (0) (:at () 3) nil))))
                '((:overlap (:move) (:insert :replace)) (:overlap (:insert :replace) (:move)))))
  (check "the parts of an unwrap go together"
         (let ((conflict nil))
           (handler-bind ((merge-conflict (lambda (c) (setf conflict (merge-conflict-conflict c)))))
             (merge-scripts (tree '(a (b c) d))
                            (diff (tree '(a (b c) d)) (tree '(a b c d)))
                            (hand-script '(:move (1 1) (:at () 0) nil))))
           (equal (sort (mapcar #'edit-kind (conflict-ours conflict)) #'string<)
                  '(:delete :move :move))))
  (check "take-ours, take-theirs and take-base resolve a conflict"
         (flet ((with (restart)
                  (handler-bind ((merge-conflict (resolving restart)))
                    (multiple-value-list
                     (merged '(a b c)
                             (hand-script '(:replace (1) nil x))
                             (hand-script '(:replace (1) nil y)))))))
           (equal (list (with 'take-ours) (with 'take-theirs) (with 'take-base))
                  '(((a x c) nil) ((a y c) nil) ((a b c) nil)))))
  (check "take-both lands ours first, or theirs first when asked"
         (flet ((with (&rest arguments)
                  (handler-bind ((merge-conflict (apply #'resolving 'take-both arguments)))
                    (merged '(a b)
                            (hand-script '(:insert () (:at () 1) x))
                            (hand-script '(:insert () (:at () 1) y))))))
           (equal (list (with) (with :ours) (with :theirs))
                  '((a x y b) (a x y b) (a y x b)))))
  (check "take-both is offered only for a conflict of kind :same-gap"
         (let ((offered '()))
           (handler-bind ((merge-conflict (lambda (c)
                                            (push (and (find-restart 'take-both c) t) offered))))
             (merged '(a b) (hand-script '(:insert () (:at () 1) x)) (hand-script '(:insert () (:at () 1) y)))
             (merged '(a b) (hand-script '(:replace (0) nil x)) (hand-script '(:replace (0) nil y))))
           (equal offered '(nil t))))
  (check "take-both refuses a side that is neither :ours nor :theirs"
         (eq (type-error-datum-of
              (lambda ()
                (handler-bind ((merge-conflict (resolving 'take-both :sideways)))
                  (merged '(a b) (hand-script '(:insert () (:at () 1) x))
                          (hand-script '(:insert () (:at () 1) y))))))
             :sideways))
  (check "the functions take-ours, take-theirs, take-base and take-both invoke their restarts"
         (flet ((with (function &rest arguments)
                  (handler-bind ((merge-conflict (lambda (c)
                                                   (apply function (append arguments (list c))))))
                    (merged '(a b)
                            (hand-script '(:insert () (:at () 1) x))
                            (hand-script '(:insert () (:at () 1) y))))))
           (equal (list (with #'take-ours) (with #'take-theirs) (with #'take-base)
                        (with #'take-both :theirs))
                  '((a x b) (a y b) (a b) (a y x b)))))
  (check "the functions return NIL where their restart is not active"
         (equal (list (take-ours) (take-theirs) (take-base) (take-both))
                '(nil nil nil nil)))
  (check "edits that don't apply together make one conflict of kind :whole"
         ;; Ours moves p into q and r into p; theirs moves q into r.  No two
         ;; of the moves land in each other, but the three make a cycle.
         (let ((base '((p) (q) (r) s))
               (ours (hand-script '(:move (0) (:at (1) 1) nil) '(:move (2) (:at (0) 1) nil)))
               (theirs (hand-script '(:move (1) (:at (2) 1) nil) '(:replace (3) nil z))))
           (flet ((with (restart)
                    (handler-bind ((merge-conflict (resolving restart)))
                      (multiple-value-list (merged base ours theirs)))))
             (equal (list (multiple-value-list (merged base ours theirs))
                          (with 'take-ours) (with 'take-theirs) (with 'take-base))
                    '((((p) (q) (r) s) (:whole))
                      (((q (p (r))) s) nil)
                      (((p) (r (q)) z) nil)
                      (((p) (q) (r) s) nil))))))
  (check "a conflict of kind :whole holds every edit not shared"
         (let ((kinds '()))
           (handler-bind ((merge-conflict
                            (lambda (c)
                              (let ((conflict (merge-conflict-conflict c)))
                                (push (list (conflict-kind conflict)
                                            (length (conflict-ours conflict))
                                            (length (conflict-theirs conflict)))
                                      kinds)))))
             (merged '((p) (q) (r) s)
                     (hand-script '(:move (0) (:at (1) 1) nil) '(:move (2) (:at (0) 1) nil))
                     (hand-script '(:move (1) (:at (2) 1) nil) '(:replace (3) nil z))))
           (equal kinds '((:whole 2 2)))))
  (check "merge-scripts takes lists of edits as well as scripts"
         (equal (merged '(a b c) (script-edits (hand-script '(:replace (0) nil x)))
                        (script-edits (hand-script '(:replace (2) nil y))))
                '(x b y)))
  (check "a script that doesn't fit the base is an edit-error"
         (equal (list (edit-error-reason-of
                       (lambda () (merge-scripts (tree '(a)) (hand-script '(:delete (5) nil nil)) '())))
                      (edit-error-reason-of
                       (lambda () (merge-scripts (tree '(a)) '() (hand-script '(:delete (5) nil nil))))))
                '(:no-such-node :no-such-node)))
  (check "merge-scripts refuses a base that is not a node, and scripts that are not scripts"
         (equal (list (type-error-datum-of (lambda () (merge-scripts '(a) '() '())))
                      (type-error-datum-of (lambda () (merge-scripts (tree '(a)) 7 '()))))
                '((a) 7)))
  (check "merge-conflict is a condition of the library, not an error, with a report"
         (let ((condition (make-condition 'merge-conflict)))
           (all-true (typep condition 'structural-diff-condition)
                     (typep condition '(not error))
                     (eq (merge-conflict-conflict condition) nil)
                     (string= (princ-to-string condition) "The two sides of a merge conflict.")))))

;;; MERGE-TREES.

(define-group merge-trees
  (check "edits to different parts of two trees merge"
         (equal (multiple-value-list (merged-trees '(a b c d) '(a x b c d) '(a b c y d)))
                '((a x b c y d) nil)))
  (check "two changes inside one list merge when they touch different elements"
         (equal (multiple-value-list (merged-trees '(defun f (x) (+ x 1 2))
                                                   '(defun f (y) (+ x 1 2))
                                                   '(defun f (x) (+ x 1 3))))
                '((defun f (y) (+ x 1 3)) nil)))
  (check "a conflict keeps the base there and is returned"
         (equal (multiple-value-list (merged-trees '(f 1 a) '(f 2 a) '(f 3 b)))
                '((f 1 b) (:overlap))))
  (check "merge-trees passes its keys on to diff"
         (eql (type-error-datum-of (lambda () (merge-trees (tree 'a) (tree 'a) (tree 'a) :budget -1)))
              -1))
  (check "merge-trees refuses sides that are not nodes"
         (equal (list (type-error-datum-of (lambda () (merge-trees (tree 'a) 'b (tree 'a))))
                      (type-error-datum-of (lambda () (merge-trees (tree 'a) (tree 'a) 'c))))
                '(b c))))

;;; MERGE-SOURCE.

(define-group merge-source
  (check "edits to different forms merge, and the rest is kept as it was"
         (equal (multiple-value-list
                 (merged-text (lines "(defun f (x) (+ x 1))  ; one" "" "(defun g () 2)")
                              (lines "(defun f (x) (+ x 10))  ; one" "" "(defun g () 2)")
                              (lines "(defun f (x) (+ x 1))  ; one" "" "(defun g () 20)")))
                (list (lines "(defun f (x) (+ x 10))  ; one" "" "(defun g () 20)") 0)))
  (check "an unwrap on one side and an edit inside on the other merge"
         (string= (merged-text (lines "(let ((x 1))" "  (foo x)" "  (bar x))")
                               (lines "(progn" "  (foo 1)" "  (bar 1))")
                               (lines "(let ((x 1))" "  (foo x)" "  (baz x))"))
                  (lines "(progn" "  (foo 1)" "  (baz 1))")))
  (check "a move on one side and an edit of the moved form on the other merge"
         (string= (merged-text (lines "(a)" "(b)") (lines "(b)" "(a)") (lines "(a)" "(b 1)"))
                  (lines "(b 1)" "(a)")))
  (check "a form moved and changed on one side, and changed on the other, conflicts where it moved"
         (string= (merged-text (lines "(defun a () 1)" "" "(defparameter *x* 10)")
                               (lines "(defparameter *x* 20)" "" "(defun a () 1)")
                               (lines "(defun a () 1)" "" "(defparameter *x* 30)"))
                  (lines "<<<<<<< ours" "(defparameter *x* 20)" "=======" "(defparameter *x* 30)"
                         ">>>>>>> theirs" "" "(defun a () 1)")))
  (check "new layout gives way to an edit of the same node, and the edit takes the layout"
         (string= (merged-text (lines "(defun f ()" "  1)") (lines "(defun f () 1)") (lines "(defun f ()" "  2)"))
                  (lines "(defun f () 2)")))
  (check "new layout gives way to a delete"
         (string= (merged-text (lines "(a)" "(defun f ()" "  1)") (lines "(a)" "(defun f () 1)") (lines "(a)"))
                  (lines "(a)")))
  (check "a comment one side adds or changes above a form the other side deletes conflicts"
         (equal (list (multiple-value-list
                       (merged-text (lines "(a)" "(b)") (lines "(a)" ";; about b" "(b)") (lines "(a)")))
                      (multiple-value-list
                       (merged-text (lines "(a)" "(b)") (lines "(a)") (lines "(a)" ";; about b" "(b)")))
                      (multiple-value-list
                       (merged-text (lines "(a)" ";; old" "(b)") (lines "(a)" ";; new" "(b)") (lines "(a)")))
                      (multiple-value-list
                       (merged-text (lines "(a)" "(b)") (lines "(a)" "#| about b |#" "(b)") (lines "(a)"))))
                (list (list (lines "(a)" "<<<<<<< ours" ";; about b" "(b)" "=======" ">>>>>>> theirs") 1)
                      (list (lines "(a)" "<<<<<<< ours" "=======" ";; about b" "(b)" ">>>>>>> theirs") 1)
                      (list (lines "(a)" "<<<<<<< ours" ";; new" "(b)" "=======" ">>>>>>> theirs") 1)
                      (list (lines "(a)" "<<<<<<< ours" "#| about b |#" "(b)" "=======" ">>>>>>> theirs") 1))))
  (check "a comment added inside a form the other side deletes conflicts too"
         (equal (multiple-value-list
                 (merged-text (lines "(a)" "(p (x)" "   (y))") (lines "(a)" "(p (x)" "   ;; about y" "   (y))")
                              (lines "(a)")))
                (list (lines "(a)" "<<<<<<< ours" "(p (x)" "   ;; about y" "   (y))" "=======" ">>>>>>> theirs")
                      1)))
  (check "a comment taken out above a form the other side deletes gives way"
         (equal (multiple-value-list
                 (merged-text (lines "(a)" ";; old" "(b)") (lines "(a)" "(b)") (lines "(a)")))
                (list (lines "(a)") 0)))
  (check "a comment added above a form the other side edits, or replaces keeping the layout, is kept"
         (equal (list (multiple-value-list
                       (merged-text (lines "(a)" "(b 1)") (lines "(a)" ";; about b" "(b 1)")
                                    (lines "(a)" "(b 2)")))
                      (multiple-value-list
                       (merged-text (lines "(a)" "(b 1)") (lines "(a)" ";; about b" "(b 1)")
                                    (lines "(a)" "x"))))
                (list (list (lines "(a)" ";; about b" "(b 2)") 0)
                      (list (lines "(a)" ";; about b" "x") 0))))
  (check "new layout gives way to a replace that has its own layout"
         (string= (merged-text (lines "(f 1)") (lines "(f  1)") (lines "(f" " (g 2))"))
                  (lines "(f" " (g 2))")))
  (check "new layout that comes with an insert goes with it when the insert is not taken"
         (string= (handler-bind ((merge-conflict #'take-theirs))
                    (merge-source (lines "(a)" "(c)") (lines "(a)" "(x) (c)") (lines "(a)" "(y)" "(c)")))
                  (lines "(a)" "(y)" "(c)")))
  (check "a delete of a form on one side and an edit of the next on the other merge"
         (equal (list (merged-text (lines "(a) (b 1)") (lines "(a) (b 2)") (lines "(b 1)"))
                      (merged-text (lines "(a)" "" "(b 1)") (lines "(a)" "" "(b 2)") (lines "(b 1)")))
                (list (lines "(b 2)") (lines "(b 2)"))))
  (check "the same form landed with different layout on each side conflicts"
         (equal (multiple-value-list
                 (merged-text (lines "(a)" "(c)") (lines "(a)" "(b 1)" "(c)") (lines "(a)" "(b  1)" "(c)")))
                (list (lines "(a)" "<<<<<<< ours" "(b 1)" "=======" "(b  1)" ">>>>>>> theirs" "(c)")
                      1)))
  (check "two different new layouts of one node conflict"
         (eql (nth-value 1 (merged-text "(f 1)" "(f  1)" "(f   1)")) 1))
  (check "layout both sides gave a form gives way where the moves that keep the form conflict"
         ;; Both sides move (h a b) into a new form, each its own, and give
         ;; it the same new layout.  The new forms conflict, so the merge
         ;; keeps the base there, and the layout has no form to go on; each
         ;; side's version keeps it.
         (equal (multiple-value-list
                 (merged-text (lines "(f (g (h a" "      b)))" "(k)")
                              (lines "(f)" "(k (p (h a" "         b)))")
                              (lines "(f)" "(k (q (h a" "         b)))")))
                (list (lines "(f)" "<<<<<<< ours" "(k (p (h a" "         b)))" "======="
                             "(k (q (h a" "         b)))" ">>>>>>> theirs")
                      1)))
  (check "the same change on both sides is made once, and so is the same delete"
         (equal (list (merged-text "(defun f () 1)" "(defun f () 2)" "(defun f () 2)")
                      (merged-text (lines "(f)" "(g)") (lines "(g)") (lines "(g)")))
                (list "(defun f () 2)" (lines "(g)"))))
  (check "an unchanged side gives the other side's text exactly"
         (let ((base (lines "(defun f (x)  ; x" "  (+ x 1))"))
               (changed (lines ";; new" "(defun f (x y)  ; x" "    (+ x y))")))
           (equal (list (merged-text base changed base) (merged-text base base changed))
                  (list changed changed))))
  (check "a conflict is written with git's markers on lines of their own"
         (equal (multiple-value-list
                 (merged-text (lines "(defun f (x)" "  (+ x 1))" "(g)")
                              (lines "(defun f (x)" "  (+ x 2))" "(g)")
                              (lines "(defun f (x)" "  (+ x 3))" "(g 1)")))
                (list (lines "(defun f (x)" "<<<<<<< ours" "  (+ x 2))" "=======" "  (+ x 3))"
                             ">>>>>>> theirs" "(g 1)")
                      1)))
  (check "the :diff3 style shows the base's lines too"
         (string= (merged-text "(f 1)" "(f 2)" "(f 3)" :style :diff3)
                  (lines "<<<<<<< ours" "(f 2)" "||||||| base" "(f 1)" "=======" "(f 3)" ">>>>>>> theirs")))
  (check "the labels and the length of the markers can be set, and an empty label leaves a bare marker"
         (string= (merged-text "(f 1)" "(f 2)" "(f 3)" :style :diff3 :marker-size 3
                                                         :ours-label "HEAD" :base-label ""
                                                         :theirs-label "topic")
                  (lines "<<< HEAD" "(f 2)" "|||" "(f 1)" "===" "(f 3)" ">>> topic")))
  (check "lines that both sides' versions of a conflict share are written once, outside the markers"
         (equal (multiple-value-list
                 (merged-text (format nil "\"a\"~%\"\"")
                              (format nil "~%\"\" \"a\"")
                              (format nil "~%#'~%42")))
                (list (format nil "~%<<<<<<< ours~%\"\"~%=======~%>>>>>>> theirs~%#'~%42") 1)))
  (check "a delete on one side and an edit on the other conflict, with the layout around them"
         (string= (merged-text (lines "(defun f () 1)" "(defun g () 2)")
                               (lines "(defun g () 2)")
                               (lines "(defun f () 10)" "(defun g () 2)"))
                  (lines "<<<<<<< ours" "=======" "(defun f () 10)" ">>>>>>> theirs" "(defun g () 2)")))
  (check "a handler of merge-conflict sees each conflict and may resolve it"
         (let ((seen 0))
           (handler-bind ((merge-conflict (lambda (c) (incf seen) (take-theirs c))))
             (multiple-value-bind (text conflicts count) (merge-source "(f 1) (g 1)" "(f 2) (g 2)" "(f 3) (g 3)")
               (equal (list text conflicts count seen) '("(f 3) (g 3)" nil 0 2))))))
  (check "two changes to opaque text merge by lines when they touch lines apart"
         (let ((base (lines "#@foo" "  line 1" "  line 2" "  line 3" "(g)"))
               (ours (lines "#@foo" "  line 1 ours" "  line 2" "  line 3" "(g)"))
               (theirs (lines "#@foo" "  line 1" "  line 2" "  line 3 theirs" "(g)")))
           (equal (list (multiple-value-list (merged-text base ours theirs))
                        (merge-fallbacks base ours theirs))
                  (list (list (lines "#@foo" "  line 1 ours" "  line 2" "  line 3 theirs" "(g)") 0)
                        '(:opaque)))))
  (check "two changes to one line of opaque text conflict"
         (equal (multiple-value-list
                 (merged-text (lines "#@foo" "  line 1" "(g)") (lines "#@foo" "  line A" "(g)")
                              (lines "#@foo" "  line B" "(g)")))
                (list (lines "#@foo" "<<<<<<< ours" "  line A" "=======" "  line B" ">>>>>>> theirs" "(g)")
                      1)))
  (check "two replaces merge by lines when the old form is opaque, or either new one is"
         (equal (list (fallback-of (lines "#@(f" " 1" " 2" " 3" " 4)") (lines "(f" " 1" " 2" " 3" " 40)")
                                   (lines "(f" " 1" " 20" " 3" " 4)"))
                      (fallback-of (lines "(f" " 1" " 2" " 3)") (lines "#@(f" " 1" " 2" " 3)")
                                   (lines "(f" " 1" " 2" " 30)"))
                      (fallback-of (lines "(f" " 1" " 2" " 3)") (lines "(f" " 1" " 2" " 30)")
                                   (lines "#@(f" " 1" " 2" " 3)")))
                (list (list (format nil "(f~% 1~% 20~% 3~% 40)") :opaque)
                      (list (format nil "#@(f~% 1~% 2~% 30)") :opaque)
                      (list (format nil "#@(f~% 1~% 2~% 30)") :opaque))))
  (check "two replaces over the node budget merge by lines, when either was"
         (equal (list (fallback-of (lines "(f" " 1" " 2" " 3)") (lines "(g" " 1" " 2" " 3)")
                                   (lines "(f" " 1" " 2" " 30)") :over-budget)
                      (fallback-of (lines "(f" " 1" " 2" " 3)") (lines "(g" " 1" " 2" " 3)")
                                   (lines "(f" " 1" " 2" " 30)") nil :over-budget))
                (make-list 2 :initial-element (list (format nil "(g~% 1~% 2~% 30)") :over-budget))))
  (check "two replaces of a node neither opaque nor over the budget don't fall back"
         (eq (fallback-of (lines "(f" " 1" " 2" " 3)") (lines "(g" " 1" " 2" " 3)")
                          (lines "(f" " 1" " 2" " 30)"))
             nil))
  (check "merge-source refuses a style, a marker size or a label it can't use"
         (equal (list (type-error-datum-of (lambda () (merge-source "a" "a" "a" :style :zdiff3)))
                      (type-error-datum-of (lambda () (merge-source "a" "a" "a" :marker-size 0)))
                      (type-error-datum-of (lambda () (merge-source "a" "a" "a" :ours-label 'x)))
                      (type-error-datum-of (lambda () (merge-source 1 "a" "a"))))
                '(:zdiff3 0 x 1))))

;;; The merge of lines.

(define-group merge-lines
  (check "a change on one side is taken"
         (equal (merge-lines #("a" "b" "c") #("a" "x" "c") #("a" "b" "c"))
                '((:stable ("a")) (:stable ("x")) (:stable ("c")))))
  (check "changes on both sides to different lines are both taken"
         (equal (merge-lines #("a" "b" "c" "d") #("a" "x" "c" "d") #("a" "b" "c" "y"))
                '((:stable ("a")) (:stable ("x")) (:stable ("c")) (:stable ("y")))))
  (check "the same change on both sides is taken once"
         (equal (merge-lines #("a" "b") #("a" "x") #("a" "x"))
                '((:stable ("a")) (:stable ("x")))))
  (check "different changes to one line are a conflict"
         (equal (merge-lines #("a" "b") #("a" "x") #("a" "y"))
                '((:stable ("a")) (:changed ("b") ("x") ("y")))))
  (check "lines added at the start and at the end"
         (equal (merge-lines #("a") #("s" "a") #("a" "e"))
                '((:stable ("s")) (:stable ("a")) (:stable ("e")))))
  (check "without resolving, every change is a changed chunk"
         (equal (merge-lines #("a" "b") #("a" "x") #("a" "b") :resolve nil)
                '((:stable ("a")) (:changed ("b") ("x") ("b")))))
  (check "the lines of a text keep their line feeds, and the last line may have none"
         (equalp (text-lines (format nil "a~%b~%c")) #("a
" "b
" "c")))
  (check "a side whose last line has no line feed gets one before the next marker"
         (string= (with-output-to-string (out nil :element-type 'character)
                    (write-merged '((:changed ("b") ("x") ("y"))) out))
                  (lines "<<<<<<< ours" "x" "=======" "y" ">>>>>>> theirs"))))

;;; The properties of a merge.

(defun random-sides (rng size)
  "A random tree of SIZE nodes or fewer and two random edits of it, each of
up to eight edits."
  (let ((base (random-tree rng size)))
    (values base
            (random-edits rng base (rng-below rng 9) 6)
            (random-edits rng base (rng-below rng 9) 6))))

(define-group merge-properties
  (check-trials "trials: merging a change against an unchanged side gives the change"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (base ours) (random-sides rng size)
      (all-true (same-tree-p (merged-trees base ours base) ours)
                (same-tree-p (merged-trees base base ours) ours))))
  (check-trials "trials: merging two identical changes gives the change, with no conflict"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (base ours) (random-sides rng size)
      (multiple-value-bind (result conflicts) (merged-trees base ours ours)
        (all-true (same-tree-p result ours) (eq conflicts nil)))))
  (check-trials "trials: edits that share no node merge without conflict, as if made together"
      (rng size :count 600 :max-size 40)
    (multiple-value-bind (base edited) (random-sides rng size)
      (let* ((a (tree base))
             (script (diff a (tree edited))))
        (multiple-value-bind (ours theirs) (independent-halves rng (script-edits script))
          (multiple-value-bind (merged conflicts) (merge-scripts a ours theirs)
            (all-true (eq conflicts nil)
                      (node-equal (apply-edits a merged)
                                  (apply-edits a (in-script-order (append ours theirs) script)))))))))
  (check-trials "trials: source edits that share no node merge as if made together, text and all"
      (rng size :count 400 :max-size 30)
    (multiple-value-bind (base target) (random-source-pair rng size)
      (let* ((tree (read-source (source-text base)))
             (script (diff-source tree (source-text target))))
        (multiple-value-bind (ours theirs) (independent-halves rng (script-edits script))
          (multiple-value-bind (merged conflicts) (merge-scripts tree ours theirs)
            (all-true (eq conflicts nil)
                      (string= (patch-source tree merged)
                               (patch-source tree (in-script-order (append ours theirs) script)))))))))
  (check-trials "trials: with no conflict, swapping the sides gives the same tree"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (base ours theirs) (random-sides rng size)
      (multiple-value-bind (one one-conflicts) (merged-trees base ours theirs)
        (multiple-value-bind (two two-conflicts) (merged-trees base theirs ours)
          (or one-conflicts two-conflicts (same-tree-p one two))))))
  (check-trials "trials: a source merge against an unchanged side, or of two identical sides, gives that side's text"
      (rng size :count 200 :max-size 30)
    (multiple-value-bind (base target) (random-source-pair rng size)
      (let ((b (source-text base))
            (t1 (source-text target)))
        (every (lambda (result) (string= result t1))
               (list (merged-text b t1 b) (merged-text b b t1) (merged-text b t1 t1))))))
  (check-trials "trials: any three texts merge, and markers are written just when conflicts are kept"
      (rng size :count 200 :max-size 30)
    (multiple-value-bind (base ours) (random-source-pair rng size)
      (let ((theirs (nth-value 1 (random-source-pair rng size))))
        (multiple-value-bind (text conflicts count)
            (merge-source (source-text base) (source-text ours) (source-text theirs))
          (all-true (stringp text) (eq (eq conflicts nil) (zerop count))))))))

(define-group merge-helpers
  (check "independent-halves keeps, on one side or the other, every edit that touches no other"
         (every (lambda (seed)
                  (multiple-value-bind (one two)
                      (independent-halves (make-rng seed)
                                          (script-edits (hand-script '(:replace (1 0) nil x)
                                                                     '(:insert () (:at (1) 0) y)
                                                                     '(:replace (2) nil z)
                                                                     '(:insert () (:at () 3) w))))
                    (equal (sort (mapcar #'edit-kind (append one two)) #'string<)
                           '(:insert :insert :replace :replace))))
                '(0 1 2 3 4 5 6 7))))

;;; GIT-MERGE.

(defun run-git-merge (&rest words)
  "Three values: what GIT-MERGE prints for WORDS, what it reports as a
problem, and its status."
  (let* ((out (make-string-output-stream :element-type 'character))
         (err (make-string-output-stream :element-type 'character))
         (status (git-merge words :stream out :error-stream err)))
    (values (get-output-stream-string out) (get-output-stream-string err) status)))

(defun file-octets (name)
  "The octets of the file named NAME."
  (with-open-file (in name :element-type '(unsigned-byte 8))
    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence octets in)
      octets)))

(defun file-text (name)
  "The text of the file named NAME, as UTF-8."
  (decode-utf-8 (file-octets name)))

(defun merge-files (base ours theirs)
  "Write BASE, OURS and THEIRS, strings or octets, to scratch files, and
return their names."
  (list (put-file "base.lisp" base) (put-file "ours.lisp" ours) (put-file "theirs.lisp" theirs)))

(define-group git-merge
  (check "a clean merge is written over our file, with status 0"
         (destructuring-bind (base ours theirs) (merge-files (lines "(f 1)" "(g 1)") (lines "(f 2)" "(g 1)")
                                                             (lines "(f 1)" "(g 2)"))
           (multiple-value-bind (out err status) (run-git-merge base ours theirs "7" "a.lisp")
             (equal (list out err status (file-text ours))
                    (list "" "" 0 (lines "(f 2)" "(g 2)"))))))
  (check "a conflict is written with git's markers and the labels, with status 1"
         (destructuring-bind (base ours theirs) (merge-files "(f 1)" "(f 2)" "(f 3)")
           (let ((status (nth-value 2 (run-git-merge base ours theirs "7" "a.lisp" "base" "HEAD" "topic"))))
             (equal (list status (file-text ours))
                    (list 1 (lines "<<<<<<< HEAD" "(f 2)" "=======" "(f 3)" ">>>>>>> topic"))))))
  (check "the labels default, and %S, %X and %Y as git before 2.44 leaves them count as not given"
         (equal (loop for words in '(() ("7" "a.lisp" "%S" "%X" "%Y"))
                      collect (destructuring-bind (base ours theirs) (merge-files "(f 1)" "(f 2)" "(f 3)")
                                (apply #'run-git-merge base ours theirs words)
                                (file-text ours)))
                (make-list 2 :initial-element
                           (lines "<<<<<<< ours" "(f 2)" "=======" "(f 3)" ">>>>>>> theirs"))))
  (check "--diff3 and the marker size"
         (destructuring-bind (base ours theirs) (merge-files "(f 1)" "(f 2)" "(f 3)")
           (run-git-merge "--diff3" "--" base ours theirs "4")
           (string= (file-text ours)
                    (lines "<<<< ours" "(f 2)" "|||| base" "(f 1)" "====" "(f 3)" ">>>> theirs"))))
  (check "a binary side keeps our file as it is, with status 1 and a fallback for the reason :binary"
         (destructuring-bind (base ours theirs) (merge-files "(f 1)" #(40 102 0 41) "(f 3)")
           (let ((reasons '()))
             (multiple-value-bind (out err status)
                 (handler-bind ((diff-fallback (lambda (c) (push (diff-fallback-reason c) reasons))))
                   (run-git-merge base ours theirs))
               (equal (list out (search "is binary, so ours is kept." err) status
                            (coerce (file-octets ours) 'list) reasons)
                      (list "" (- (length err) 28) 1 '(40 102 0 41) '(:binary)))))))
  (check "a side that is not UTF-8 is merged by lines, octet for octet, with a fallback for the reason :not-utf-8"
         (destructuring-bind (base ours theirs)
             (merge-files #(97 10 98 10 99 10) #(97 233 10 98 10 99 10) #(97 10 98 10 99 255 10))
           (let ((reasons '()))
             (handler-bind ((diff-fallback (lambda (c) (push (diff-fallback-reason c) reasons))))
               (equal (list (nth-value 2 (run-git-merge base ours theirs))
                            (coerce (file-octets ours) 'list)
                            reasons)
                      '(0 (97 233 10 98 10 99 255 10) (:not-utf-8)))))))
  (check "a structural merge that fails falls back to a merge of lines, with a fallback for the reason :error"
         (destructuring-bind (base ours theirs) (merge-files (lines "a" "b" "c") (lines "x" "b" "c") (lines "a" "b" "y"))
           (let ((reasons '())
                 (*structural-merge* (lambda (&rest arguments)
                                       (declare (ignore arguments))
                                       (error "No structural merge today."))))
             (handler-bind ((diff-fallback (lambda (c) (push (diff-fallback-reason c) reasons))))
               (equal (list (nth-value 2 (run-git-merge base ours theirs)) (file-text ours) reasons)
                      (list 0 (lines "x" "b" "y") '(:error)))))))
  (check "a merge of lines in a fallback writes the labels in its markers"
         (destructuring-bind (base ours theirs) (merge-files #(97 233 10) #(98 233 10) #(99 233 10))
           (equal (list (nth-value 2 (run-git-merge base ours theirs "7" "a.lisp" "B" "O" "T"))
                        (coerce (file-octets ours) 'list))
                  (list 1 (append (map 'list #'char-code (format nil "<<<<<<< O~%")) '(98 233 10)
                                  (map 'list #'char-code (format nil "=======~%")) '(99 233 10)
                                  (map 'list #'char-code (format nil ">>>>>>> T~%")))))))
  (check "--help prints the usage, with status 0"
         (multiple-value-bind (out err status) (run-git-merge "--help")
           (all-true (eql (search "Usage: cl-structural-diff-git --merge" out) 0) (string= err "")
                     (eql status 0))))
  (check "a mistake in the words, or a marker size that isn't one, gives status 2 and the usage"
         (destructuring-bind (base ours theirs) (merge-files "(a)" "(a)" "(a)")
           (every (lambda (words)
                    (multiple-value-bind (out err status) (apply #'run-git-merge words)
                      (all-true (string= out "") (eql status 2)
                                (search "Usage: cl-structural-diff-git --merge" err))))
                  (list '("--zdiff3" "a" "b") '("--diff3") (list base ours) (list base ours theirs "x")
                        (list base ours theirs "0")
                        (list base ours theirs "7" "p" "1" "2" "3" "4")))))
  (check "a file that can't be read, or written, gives status 2"
         (destructuring-bind (base ours theirs) (merge-files "(f 1)" "(f 2)" "(f 1)")
           (let* ((calls 0)
                  (parser (lambda (name)
                            (if (and (string= name ours) (> (incf calls) 1))
                                ;; A file under a file, which no system can make.
                                (pathname (concatenate '(vector character) base "/ours.lisp"))
                                (pathname name)))))
             (multiple-value-bind (out err status)
                 (run-git-merge base (namestring (checkout-file ".scratch/git/missing.lisp")) theirs)
               (declare (ignore out))
               (all-true (eql status 2) (search "Can't read" err)
                         (let* ((err-stream (make-string-output-stream :element-type 'character))
                                (status (git-merge (list base ours theirs)
                                                   :stream (make-broadcast-stream)
                                                   :error-stream err-stream
                                                   :path-parser parser)))
                           (all-true (eql status 2)
                                     (search "Can't write" (get-output-stream-string err-stream)))))))))
  (check "a word of one or two characters is a file and not an option"
         (multiple-value-bind (out err status) (run-git-merge "x" "y" "z")
           (all-true (string= out "") (eql (search "cl-structural-diff-git: Can't read x" err) 0)
                     (eql status 2))))
  (check "text that isn't ASCII is written back in UTF-8"
         ;; Lambda, prime and a mathematical italic x, written as codes so
         ;; that this file stays ASCII.
         (let ((lambda-text (string-of-code-points #x3BB))
               (prime-text (string-of-code-points #x2032))
               (x-text (string-of-code-points #x1D465)))
           (destructuring-bind (base ours theirs)
               (merge-files (lines (format nil "(~A 1)" lambda-text) "(x)" (format nil "(~A 1)" prime-text))
                            (lines (format nil "(~A 2)" lambda-text) "(x)" (format nil "(~A 1)" prime-text))
                            (lines (format nil "(~A 1)" lambda-text) "(x)" (format nil "(~A 1 ~A)" prime-text x-text)))
             (all-true (eql (nth-value 2 (run-git-merge base ours theirs)) 0)
                       (string= (file-text ours)
                                (lines (format nil "(~A 2)" lambda-text) "(x)"
                                       (format nil "(~A 1 ~A)" prime-text x-text))))))))

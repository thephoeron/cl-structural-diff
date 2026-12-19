;;;; tests/source-diff.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of the key hook and the :TRIVIA edit of the
;;;; core, and the source diff (keys, DIFF-SOURCE, PATCH-SOURCE,
;;;; RENDER-SOURCE-DIFF and SOURCE-CHANGES), with trials on pairs of texts
;;;; from the generator of source pairs.

(in-package #:cl-structural-diff/tests)

;;; Helpers.

(defun second-label (node)
  "The label of the second child of NODE, a key for the tests of :KEY."
  (let ((children (node-children node)))
    (and (> (length children) 1) (node-label (aref children 1)))))

(defun kinds-and-paths (script)
  "The kind and path of each edit of SCRIPT."
  (mapcar (lambda (edit) (list (edit-kind edit) (edit-path edit))) (script-edits script)))

(defun leaf (kind label &optional trivia)
  (make-node kind :label label :trivia trivia))

(defun branch (trivia &rest children)
  (make-node :list :trivia trivia :children children))

(defun strip-view (view side)
  "The text of SIDE, :BASE or :TARGET, in VIEW, a plain inline view: the
marks taken away, with the text of the other side's marks."
  (let ((out (make-string-output-stream :element-type 'character))
        (stack '())
        (i 0)
        (n (length view)))
    (flet ((at (mark)
             (and (<= (+ i (length mark)) n) (string= mark view :start2 i :end2 (+ i (length mark))))))
      (loop while (< i n)
            do (cond ((or (at "[-") (at "[&")) (push :base stack) (incf i 2))
                     ((or (at "{+") (at "{&")) (push :target stack) (incf i 2))
                     ((and (or (at "[<") (at "{>")) (< (+ i 2) n) (digit-char-p (char view (+ i 2))))
                      (push (if (at "[<") :base :target) stack)
                      (incf i 2)
                      (loop while (digit-char-p (char view i)) do (incf i))
                      (incf i))
                     ((or (at "-]") (at "+}") (at "<]") (at ">}") (at "&]") (at "&}"))
                      (pop stack)
                      (incf i 2))
                     (t
                      (unless (member (if (eq side :base) :target :base) stack)
                        (write-char (char view i) out))
                      (incf i)))))
    (get-output-stream-string out)))

(defun space-char-p (char)
  (member char '(#\Space #\Tab #\Linefeed #\Return #\Page)))

(defun without-space (text)
  "TEXT with its white space taken out."
  (remove-if #'space-char-p text))

(defun marks-hug-p (view)
  "True if no mark of VIEW, a plain inline view, starts with white space."
  (loop for i from 0 below (1- (length view))
        always (let ((mark (subseq view i (+ i 2))))
                 (cond ((member mark '("[-" "{+" "[&" "{&") :test #'string=)
                        (not (space-char-p (char view (+ i 2)))))
                       ((and (member mark '("[<" "{>") :test #'string=)
                             (digit-char-p (char view (+ i 2))))
                        (let ((after (position-if-not #'digit-char-p view :start (+ i 2))))
                          (not (space-char-p (char view (1+ after))))))
                       (t t)))))

(defun pair-texts (rng size &rest keys)
  "Two texts of source from the generator of source pairs: a base and a
target."
  (multiple-value-bind (base target) (apply #'random-source-pair rng size keys)
    (values (source-text base) (source-text target))))

(defun code-point-place (text offset)
  "Three values: the index in TEXT, and the line from 1 and the column from
0, of the code point offset OFFSET, counted here without the library."
  (let ((index 0)
        (line 1)
        (column 0)
        (n (length text)))
    (dotimes (k offset)
      (declare (ignorable k))
      (let ((char (char text index)))
        (cond ((char= char #\Linefeed) (incf line) (setf column 0) (incf index))
              ((char= char #\Return)
               (if (and (< (1+ index) n) (char= (char text (1+ index)) #\Linefeed))
                   (setf column (1+ column))
                   (progn (incf line) (setf column 0)))
               (incf index))
              ((and (<= #xD800 (char-code char) #xDBFF) (< (1+ index) n)
                    (<= #xDC00 (char-code (char text (1+ index))) #xDFFF))
               (incf column)
               (incf index 2))
              (t (incf column) (incf index)))))
    (values index line column)))

(defun range-agrees-p (text range)
  "True if RANGE, six integers, gives lines and columns that agree with its
offsets in TEXT."
  (or (null range)
      (multiple-value-bind (i1 line1 column1) (code-point-place text (first range))
        (declare (ignore i1))
        (multiple-value-bind (i2 line2 column2) (code-point-place text (second range))
          (declare (ignore i2))
          (equal (list line1 column1 line2 column2) (cddr range))))))

(defun range-text (text range)
  "The text of TEXT that RANGE covers."
  (subseq text (code-point-place text (first range)) (code-point-place text (second range))))

(defun unchanged-text (text ranges)
  "The text of TEXT that no range of RANGES covers, in order."
  (apply #'concatenate '(vector character) (unchanged-stretches text ranges)))

(defun unchanged-stretches (text ranges)
  "The stretches of TEXT that no range of RANGES covers, in order, as
strings, empty ones left out."
  (let ((covered (sort (mapcar (lambda (range) (cons (first range) (second range)))
                               (remove nil ranges))
                       #'< :key #'car))
        (position 0)
        (stretches '()))
    (dolist (span covered)
      (when (> (car span) position)
        (push (range-text text (list position (car span))) stretches))
      (setf position (max position (cdr span))))
    (let ((rest (subseq text (code-point-place text position))))
      (when (plusp (length rest))
        (push rest stretches)))
    (nreverse stretches)))

(defun definitions-text (names bodies)
  "A text of one DEFUN for each of NAMES, with the body from BODIES."
  (format nil "~{~A~%~}"
          (mapcar (lambda (name body) (format nil "(defun ~A (x)~%  ~A)" name body))
                  names bodies)))

(defun shuffled (rng list)
  "LIST in a random order."
  (let ((vector (coerce list 'vector)))
    (loop for i from (1- (length vector)) downto 1
          do (rotatef (aref vector i) (aref vector (rng-below rng (1+ i)))))
    (coerce vector 'list)))

(defun source-script (&rest forms)
  "The edits FORMS stand for, each an edit as SCRIPT-TO-SEXP writes it."
  (script-edits (sexp-to-script (list :edit-script forms '()))))

(defun without-trivia-edits (script)
  "The edits of SCRIPT but its :TRIVIA edits: a part of a script."
  (remove :trivia (script-edits script) :key #'edit-kind))

(defun quietly (function &rest arguments)
  "Call FUNCTION on ARGUMENTS, letting no DIFF-FALLBACK out."
  (handler-bind ((diff-fallback (lambda (condition) (declare (ignore condition)) nil)))
    (apply function arguments)))

(defun without-opaque-or-dots-p (node)
  "True if no node of the tree NODE is opaque or a dotted list, and every
prefix holds as many objects as its syntax takes: a part of a script can
make a tree that no text stands for, such as #C with two objects."
  (and (not (member (node-kind node) '(:opaque :dotted-list)))
       (case (node-kind node)
         ((:source :list :vector) t)
         (:reader-conditional (= (length (node-children node)) 2))
         ((:symbol :number :string :character :bit-vector :label-reference) t)
         (t (= (length (node-children node)) 1)))
       (every #'without-opaque-or-dots-p (node-children node))))

(defun read-all (text)
  "The objects CL:READ reads from TEXT, in a package of its own."
  (let ((*package* (or (find-package "CL-STRUCTURAL-DIFF/TESTS/SCRATCH")
                       (make-package "CL-STRUCTURAL-DIFF/TESTS/SCRATCH" :use '()))))
    (with-standard-io-syntax
      (let ((*package* (find-package "CL-STRUCTURAL-DIFF/TESTS/SCRATCH"))
            (*read-eval* nil))
        (with-input-from-string (in text)
          (loop for form = (read in nil in)
                until (eq form in)
                collect form))))))

;;; The key hook of DIFF.

(define-group keyed-matching
  (check "without a key, forms that differ only in their names keep their places"
         (equal (kinds-and-paths (diff (tree '((def f 1 2 3 4) (def g 5 6 7 8)))
                                       (tree '((def g 1 2 3 4) (def f 5 6 7 8)))))
                '((:replace (0 1)) (:replace (1 1)))))
  (check "with a key, the children of the roots with the same key are paired first"
         (let ((script (diff (tree '((def f 1 2 3 4) (def g 5 6 7 8)))
                             (tree '((def g 1 2 3 4) (def f 5 6 7 8)))
                             :key #'second-label)))
           (all-true (equal (first (kinds-and-paths script)) '(:move (1)))
                     (notany (lambda (edit) (member (edit-path edit) '((0 1) (1 1)) :test #'equal))
                             (script-edits script)))))
  (check "a key that comes more than once pairs the first with the first"
         (equal (kinds-and-paths (diff (tree '((def f 1) (def f 2) x)) (tree '((def f 2) (def f 1) x))
                                       :key #'second-label))
                '((:replace (0 2)) (:replace (1 2)))))
  (check "children with the same key that can't be paired are left to the other steps"
         (equal (kinds-and-paths (diff (tree '((def f 1 2) #(def f 1 2)))
                                       (tree '(#(def f 1 2) (def f 1 2)))
                                       :key #'second-label))
                '((:move (1)))))
  (check "the key matters only for the children of the roots"
         (equal (kinds-and-paths (diff (tree '(((def f 1 2) (def g 3 4))))
                                       (tree '(((def g 1 2) (def f 3 4))))
                                       :key #'second-label))
                '((:replace (0 0 1)) (:replace (0 1 1)))))
  (check "diff checks its key: a type error names it"
         (equal (list (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :key 3)))
                      (type-error-datum-of (lambda () (diff (tree 'a) (tree 'b) :key "k"))))
                '(3 "k"))))

;;; The :TRIVIA edit.

(define-group trivia-edits
  (let ((base (branch nil (leaf :symbol "a") (leaf :symbol "b" '(:before ((:whitespace " "))))))
        (target (branch '(:end ((:whitespace " ")))
                        (leaf :symbol "a")
                        (leaf :symbol "b" '(:before ((:whitespace "  ")))))))
    (check "with :trivia, each node that stays and whose trivia differs gets a :trivia edit"
           (equal (mapcar (lambda (edit) (list (edit-kind edit) (edit-path edit) (edit-tree edit)))
                          (script-edits (diff base target :trivia t)))
                  '((:trivia () (:end ((:whitespace " "))))
                    (:trivia (1) (:before ((:whitespace "  ")))))))
    (check "without :trivia, a change of trivia is no edit, as before"
           (equal (script-edits (diff base target)) '()))
    (check "apply-edits gives a node its new trivia"
           (let ((made (apply-edits base (diff base target :trivia t))))
             (equal (list (node-trivia made) (node-trivia (aref (node-children made) 1)))
                    '((:end ((:whitespace " "))) (:before ((:whitespace "  ")))))))
    (check "invert takes the trivia back"
           (let* ((script (diff base target :trivia t))
                  (back (apply-edits target (invert script base))))
             (equal (list (node-trivia back) (node-trivia (aref (node-children back) 1)))
                    '(nil (:before ((:whitespace " ")))))))
    (check "a script with :trivia edits prints and reads back"
           (let ((sexp (script-to-sexp (diff base target :trivia t))))
             (equal (script-to-sexp (sexp-to-script sexp)) sexp)))
    (check "sexp-to-script refuses a :trivia edit with a place or a shape"
           (equal (list (edit-error-reason-of
                         (lambda () (sexp-to-script
                                     '(:edit-script ((:trivia (0) (:at () 0) nil nil
                                                      (:provenance nil :node 1 nil)))
                                       ()))))
                        (edit-error-reason-of
                         (lambda () (sexp-to-script
                                     '(:edit-script ((:trivia (0) nil nil :wrap
                                                      (:provenance nil :node 1 nil)))
                                       ())))))
                  '(:malformed :malformed))))
  (let ((base (branch nil (leaf :symbol "a") (branch nil (leaf :symbol "b") (leaf :symbol "c")))))
    (check "a moved node takes its new trivia with it"
           (let* ((target (branch nil (branch '(:before ((:comment "; x") (:whitespace "
")))
                                              (leaf :symbol "b") (leaf :symbol "c"))
                                  (leaf :symbol "a" '(:before ((:whitespace " "))))))
                  (made (apply-edits base (diff base target :trivia t))))
             (equal (mapcar #'node-trivia (coerce (node-children made) 'list))
                    (mapcar #'node-trivia (coerce (node-children target) 'list)))))
    (flet ((hand-edit (kind path &optional tree)
             (first (script-edits
                     (sexp-to-script
                      (list :edit-script
                            (list (list kind path nil tree nil '(:provenance nil :node 1 nil)))
                            '()))))))
      (let ((trivia (hand-edit :trivia '(1) '(:before ((:whitespace " ")))))
            (other-trivia (hand-edit :trivia '(1) '(:before ((:whitespace "  ")))))
            (move (first (script-edits (sexp-to-script
                                        '(:edit-script ((:move (1) (:at () 0) nil nil
                                                         (:provenance nil :node 1 nil)))
                                          ())))))
            (delete (hand-edit :delete '(1)))
            (inner (hand-edit :trivia '(1 0) '(:before ((:whitespace " "))))))
        (check "a :trivia edit and a move of one node don't overlap, and apply together"
               (equal (list (edits-overlap-p trivia move)
                            (edits-overlap-p move trivia)
                            (node-trivia (aref (node-children (apply-edits base (list move trivia))) 0)))
                      '(nil nil (:before ((:whitespace " "))))))
        (check "two :trivia edits of one node overlap, and so do a :trivia edit and a delete of it"
               (all-true (edits-overlap-p trivia other-trivia)
                         (edits-overlap-p trivia delete)
                         (edits-overlap-p delete inner)))
        (check "apply-edits refuses a :trivia edit of no node, twice on one node, or on what is deleted"
               (equal (list (edit-error-reason-of (lambda () (apply-edits base (list (hand-edit :trivia '(5) nil)))))
                            (edit-error-reason-of (lambda () (apply-edits base (list trivia other-trivia))))
                            (edit-error-reason-of (lambda () (apply-edits base (list delete trivia))))
                            (edit-error-reason-of (lambda () (apply-edits base (list delete inner))))
                            (let ((odd (hand-edit :trivia '(1) nil)))
                              (setf (edit-path odd) 5)
                              (edit-error-reason-of (lambda () (apply-edits base (list odd))))))
                      '(:no-such-node :twice :inside-removed :inside-removed :no-such-node)))))))

;;; Keys of top-level forms.

(defun key-of (text)
  "The key of the first top-level form of TEXT."
  (top-level-key (aref (node-children (quietly #'read-source text)) 0)))

(define-group source-keys
  (check "a definition is keyed by its operator and its name"
         (equal (mapcar #'key-of '("(defun foo (x) x)" "(defclass point () ())"
                                   "(define-condition oops (error) ())" "(defsystem \"x\")"
                                   "(defun (setf foo) (v x) v)"))
                '(("DEFUN" "FOO") ("DEFCLASS" "POINT") ("DEFINE-CONDITION" "OOPS")
                  nil ("DEFUN" "(SETF FOO)"))))
  (check "a method is keyed by its qualifiers and required specializers too"
         (equal (mapcar #'key-of '("(defmethod m :around ((c circle) y &optional z) y)"
                                   "(defmethod m ((x (eql :a)) y) x)"
                                   "(defmethod m (x) x)"
                                   "(defmethod (setf m) :before :after (v (o point)) v)"
                                   "(defmethod m ((x (a . b))) x)"))
                '(("DEFMETHOD" "M" (":AROUND") ("CIRCLE" "T"))
                  ("DEFMETHOD" "M" () ("(EQL :A)" "T"))
                  ("DEFMETHOD" "M" () ("T"))
                  ("DEFMETHOD" "(SETF M)" (":BEFORE" ":AFTER") ("T" "POINT"))
                  ("DEFMETHOD" "M" () ("(A . B)")))))
  (check "in-package is keyed by its argument"
         (equal (mapcar #'key-of '("(in-package :foo)" "(IN-PACKAGE #:foo)" "(in-package \"foo\")"))
                '(("IN-PACKAGE" ":FOO") ("IN-PACKAGE" "#:FOO") ("IN-PACKAGE" "\"foo\""))))
  (check "symbols are folded as the standard reader folds them, and the operator loses its package"
         (equal (mapcar #'key-of '("(DEFUN Foo ())" "(cl:defun foo ())" "(defun |Foo| ())"
                                   "(defun f\\oo ())" "(defun pkg::bar ())"))
                '(("DEFUN" "FOO") ("DEFUN" "FOO") ("DEFUN" "Foo") ("DEFUN" "FoO")
                  ("DEFUN" "PKG::BAR"))))
  (check "each #+ or #- around a form comes first in its key"
         (equal (mapcar #'key-of '("#+sbcl (defun f ())" "#+(or SBCL ccl) #-abcl (defvar *v* 1)"
                                   "#+sbcl (frob)"))
                '((("#+" "SBCL") "DEFUN" "F")
                  (("#+" "(OR SBCL CCL)") ("#-" "ABCL") "DEFVAR" "*V*")
                  nil)))
  (check "trivia is no part of a key"
         (equal (key-of "(defmethod ; why
  m #| q |# :around ((c   circle)) c)")
                '("DEFMETHOD" "M" (":AROUND") ("CIRCLE"))))
  (check "other forms have no key"
         (equal (mapcar #'key-of '("(foo bar)" "(defun)" "(defun 1 ())" "x" "\"s\"" "(def)"
                                   "((defun f ()))" "#(defun f ())" "(in-package)"))
                '(nil nil nil nil nil nil nil nil nil)))
  (check "top-level-key checks its argument"
         (equal (type-error-datum-of (lambda () (top-level-key "(defun f ())")))
                "(defun f ())")))

;;; DIFF-SOURCE.

(define-group source-diff
  (check "diff-source gives the script and the trees of both texts"
         (multiple-value-bind (script base target) (diff-source "(a b)" "(a c)")
           (all-true (typep script 'edit-script)
                     (string= (write-source base) "(a b)")
                     (string= (write-source target) "(a c)"))))
  (check "its edits and regions name the definition :common-lisp"
         (every (lambda (provenance) (eq (provenance-definition provenance) :common-lisp))
                (let ((script (diff-source "(a b)" "(a c)")))
                  (append (mapcar #'edit-provenance (script-edits script))
                          (mapcar #'region-provenance (script-regions script))))))
  (check "definitions that change places move whole, keyed by name"
         (equal (kinds-and-paths (diff-source (definitions-text '("f" "g") '("(+ x 1)" "(+ x 2)"))
                                              (definitions-text '("g" "f") '("(+ x 3)" "(+ x 4)"))))
                '((:move (1)) (:trivia (1)) (:replace (1 3 2)) (:trivia (0)) (:replace (0 3 2)))))
  (check "a respelled operator or name still pairs its form"
         (equal (kinds-and-paths (diff-source (format nil "(defun foo (x) 1)~%(defun bar (y) 2)")
                                              (format nil "(DEFUN bar (y) 2)~%(cl:defun FOO (x) 1)")))
                '((:move (1)) (:trivia (1)) (:replace (1 0)) (:trivia (0)) (:replace (0 0))
                  (:replace (0 1)))))
  (check "the same definition under another guard is another form"
         (equal (kinds-and-paths (diff-source "#+sbcl (defun f () 1) #-sbcl (defun f () 2)"
                                              "#-sbcl (defun f () 2) #+sbcl (defun f () 3)"))
                '((:move (1)) (:trivia (1)) (:trivia (0)) (:replace (0 1 3)))))
  (check "keyword arguments go on to diff"
         (equal (mapcar (lambda (edit) (provenance-fallback (edit-provenance edit)))
                        (script-edits (quietly #'diff-source "((f 1 2 3))" "((f 1 2 4))"
                                               :budget 0 :threshold 4/5)))
                '(:over-budget)))
  (check "diff-source checks its texts"
         (let ((node (make-node :list)))
           (equal (list (type-error-datum-of (lambda () (diff-source 'a "b")))
                        (type-error-datum-of (lambda () (diff-source "a" node))))
                  (list 'a node)))))

;;; PATCH-SOURCE.

(define-group source-patching
  (check "the script diff-source makes gives the target text exactly"
         (let ((base (format nil ";;; Head.~%(defun f (x)~%  ;; One.~%  (+ x 1))~%"))
               (target (format nil ";;; Head!~%(defun f (x)~%    ;; One.~%  (+ x 2))  ; tail~%")))
           (string= (patch-source base (diff-source base target)) target)))
  (check "no edits give the base back, and a tree works as well as a text"
         (let ((text (format nil "(a~%  b) ; c~%")))
           (all-true (string= (patch-source text '()) text)
                     (string= (patch-source (read-source text) (diff-source text "(a b)")) "(a b)"))))
  (check "part of a script keeps the rest of the text as it was"
         (let* ((base (format nil "(defun f () 1)~%;; keep~%(defun g ()  2)~%"))
                (script (diff-source base (format nil "(defun f () 10)~%;; keep~%(defun g () 20)~%")))
                (first-replace (find :replace (script-edits script) :key #'edit-kind)))
           (string= (patch-source base (list first-replace))
                    (format nil "(defun f () 10)~%;; keep~%(defun g ()  2)~%"))))
  (check "a space goes between two neighbours that would run together"
         (let ((insert (first (script-edits (diff-source "(a b)" "(x a b)")))))
           (equal (list (patch-source "(a b)" (list insert))
                        (patch-source "(a b)" (script-edits (diff-source "(a b)" "(x a b)"))))
                  '("(x a b)" "(x a b)"))))
  (check "no space goes between a prefix and its object"
         (string= (patch-source "#+sbcl a" (diff-source "#+sbcl a" "#+ccl a")) "#+ccl a"))
  (check "a dot moves with the last element of a dotted list"
         (let ((script (diff-source "(a . b)" "(b a . c)")))
           (string= (patch-source "(a . b)" script) "(b a . c)")))
  (check "a space goes before a dot that would otherwise join the token before it"
         (string= (patch-source "((x). b)" (without-trivia-edits (diff-source "((x). b)" "((x) c . b)")))
                  "((x) c . b)"))
  (check "a character after a backslash ends no token, so a space goes after it"
         (string= (patch-source "(#||#)" (without-trivia-edits (diff-source "(#||#)" "(#\\( #||#)")))
                  "(#\\( #||#)"))
  (check "the target's own text decides where a space goes, and one space is enough"
         (equal (list (patch-source "((q)x)"
                                    (source-script '(:delete (0 1) nil nil nil (:provenance nil :node 1 nil))
                                                 '(:insert nil (:at (0) 2) (:node :symbol "y" ()) nil
                                                   (:provenance nil :node 1 nil))))
                      (patch-source "#| c |#" (without-trivia-edits (diff-source "#| c |#" "'x #| c |#"))))
                '("((q)y)" "'x #| c |#")))
  (check "a script that replaces the whole text gives the new text"
         (string= (patch-source "(a) (b)"
                                (source-script '(:replace () nil (:node :source nil ((:node :symbol "z" ())))
                                               nil (:provenance nil :node 1 nil))))
                  "z"))
  (check "patch-source refuses a script that doesn't fit its base"
         (equal (list (edit-error-reason-of
                       (lambda () (patch-source "(a)" (diff-source "(a b c)" "(a c)"))))
                      (type-error-datum-of (lambda () (patch-source 'x '()))))
                '(:no-such-node x))))

;;; RENDER-SOURCE-DIFF.

(defparameter *render-base* (format nil "(defun f (x)~%  ;; Add one.~%  (+ x 1))~%(defun g () 2)~%"))
(defparameter *render-target* (format nil "(defun g () 2)~%(defun f (x)~%  ;; Add two.~%  (+ x 2))~%"))

(defun render (&rest keys)
  (apply #'render-body *render-base* (diff-source *render-base* *render-target*) keys))

(defun escaped (string)
  "STRING with each escape character written as <ESC>."
  (with-output-to-string (out nil :element-type 'character)
    (loop for char across string
          do (if (= (char-code char) 27)
                 (write-string "<ESC>" out)
                 (write-char char out)))))

(define-group source-rendering
  (check "the inline view marks deletions, insertions and the two ends of a move"
         (string= (render :context nil)
                  (format nil "{>1 (defun g () 2)>}~%(defun f (x)~%  [-;; Add one.-]{+;; Add two.+}~%  (+ x [-1-]{+2+}))~%[<1 (defun g () 2)<]~%")))
  (check "a mark hugs what it marks, and the white space before a deleted form still shows"
         (equal (list (render-body "(* 2 n)" (diff-source "(* 2 n)" "(* n 2)") :context nil)
                      (render-body "(f  a)" (diff-source "(f  a)" "(f   b)") :context nil)
                      (render-body (format nil "(f~%  ;; one~%  a)")
                                          (diff-source (format nil "(f~%  ;; one~%  a)")
                                                       (format nil "(f~%  ;; two~%  ;; three~%  a)"))
                                          :context nil)
                      (render-body (format nil "(f #?\"x~%  y\" w)")
                                          (diff-source (format nil "(f #?\"x~%  y\" w)")
                                                       (format nil "(f #?\"x~%  Y\" w)"))
                                          :context nil))
                (list "(* {+n+} 2 [-n-])"
                      "(f   [-a-]{+b+})"
                      (format nil "(f~%  [-;; one-]{+;; two~%  ;; three+}~%  a)")
                      (format nil "(f #?\"x~%  [-y\" w-]{+Y\" w+})"))))
  (check "white space after a changed comment, and before a deleted line, is outside the marks too"
         (equal (list (render-body (format nil "(f~%  ; one~%  a)")
                                          (diff-source (format nil "(f~%  ; one~%  a)")
                                                       (format nil "(f~%  ; two~%~%  a)"))
                                          :context nil)
                      (render-body (format nil "(f #?\"x~%  y~%z\" w)")
                                          (diff-source (format nil "(f #?\"x~%  y~%z\" w)")
                                                       (format nil "(f #?\"x~%z\" w)"))
                                          :context nil))
                (list (format nil "(f~%  [-; one-]{+; two+}~%~%  a)")
                      (format nil "(f #?\"x~%  [-y~%-]z\" w)"))))
  (check "layout inside a mark of its own side is plain text of that mark"
         (let ((base (format nil "(defun g ())~%(defun f () (a  b))~%"))
               (target (format nil "(defun f () (a b))~%(defun g ())~%"))
               (other (format nil "(defun g ())~%(defun f () (a b))~%")))
           (equal (list (render-body base (diff-source base target) :context nil)
                        (render-body base (diff-source base target) :context nil :layout t)
                        (render-body other (diff-source other (format nil "(defun f () (a))~%(defun g ())~%"))
                                            :context nil :layout t)
                        (render-body "(a b)" (diff-source "(a b)" (format nil "(a~%b)"))
                                            :context nil :layout t :style :side-by-side :width 21))
                  (list (format nil "{>1 (defun f () (a b))>}~%(defun g ())~%[<1 (defun f () (a  b))<]~%")
                        (format nil "{>1 (defun f () (a b))>}{+~%+}(defun g ())[-~%-][<1 (defun f () (a  b))<]~%")
                        (format nil "{>1 (defun f () (a))>}{+~%+}(defun g ())[-~%-][<1 (defun f () (a [-b-]))<]~%")
                        (format nil "(a[- -]b) | (a       ~%          | b)       ~%")))))
  (check "with layout, the white space that comes and goes is marked, inside the mark next to it"
         (equal (list (render-body "(* 2 n)" (diff-source "(* 2 n)" "(* n 2)") :context nil :layout t)
                      (render-body "(f  a)" (diff-source "(f  a)" "(f   b)") :context nil :layout t)
                      (escaped (render-body "(a b)" (diff-source "(a b)" (format nil "(a~%b)"))
                                                   :context nil :layout t :colour t))
                      (escaped (render-body (format nil "(a~% b) c") (diff-source (format nil "(a~% b) c") "c")
                                                   :context nil :colour t))
                      (escaped (render-body (format nil "(f \"x~%y\")")
                                                   (diff-source (format nil "(f \"x~%y\")") "(f)")
                                                   :context nil :colour t)))
                (list "(*{+ n+} 2[- n-])" "(f[-  -]{+   +}[-a-]{+b+})"
                      (format nil "(a<ESC>[31m <ESC>[0m~%b)")
                      (format nil "<ESC>[31m(a<ESC>[0m~%<ESC>[31m b)<ESC>[0mc")
                      (format nil "(f <ESC>[31m\"x<ESC>[0m~%<ESC>[31my\"<ESC>[0m)"))))
  (check "with layout, changes of white space are marked too"
         (string= (render :context nil :layout t)
                  (format nil "{>1 (defun g () 2)>}{+~%+}(defun f (x)~%  [-;; Add one.-]{+;; Add two.+}~%  (+ x [-1-]{+2+}))[-~%-][<1 (defun g () 2)<]~%")))
  (check "with context, the view is in hunks under a header of lines and counts"
         (let ((base (format nil "a~%b~%c~%d~%e~%f~%g~%"))
               (target (format nil "a~%b~%c~%D~%e~%f~%g~%")))
           (equal (list (render-body base (diff-source base target) :context 1)
                        (render-body base (diff-source base target) :context 0))
                  (list (format nil "@@ -3,3 +3,3 @@~%c~%[-d-]{+D+}~%e~%")
                        (format nil "@@ -4,1 +4,1 @@~%[-d-]{+D+}~%")))))
  (check "changes far apart make hunks of their own"
         (let ((base (format nil "a~%b~%c~%d~%e~%f~%g~%"))
               (target (format nil "A~%b~%c~%d~%e~%f~%G~%")))
           (string= (render-body base (diff-source base target) :context 1)
                    (format nil "@@ -1,2 +1,2 @@~%[-a-]{+A+}~%b~%@@ -6,2 +6,2 @@~%f~%[-g-]{+G+}~%"))))
  (check "with colour, ANSI colours stand for the marks, and stop at line ends"
         (string= (escaped (render :context nil :colour t))
                  (format nil "<ESC>[36m<1>(defun g () 2)<ESC>[0m~%(defun f (x)~%  <ESC>[31m;; Add one.<ESC>[0m<ESC>[32m;; Add two.<ESC>[0m~%  (+ x <ESC>[31m1<ESC>[0m<ESC>[32m2<ESC>[0m))~%<ESC>[36m<1>(defun g () 2)<ESC>[0m~%")))
  (check "side by side, the base is on the left and the target on the right"
         (string= (render :style :side-by-side :width 61 :context nil)
                  (format nil "~{~A~%~}"
                          '("(defun f (x)                  | {>1 (defun g () 2)>}         "
                            "  [-;; Add one.-]             | (defun f (x)                 "
                            "  (+ x [-1-]))                |   {+;; Add two.+}            "
                            "[<1 (defun g () 2)<]          |   (+ x {+2+}))               "))))
  (check "side by side, long lines wrap within their column"
         (string= (render :style :side-by-side :width 25 :context 0)
                  (format nil "~{~A~%~}"
                          '("@@ -1 +1 @@"
                            "(defun f (x | {>1 (defun "
                            ")           | g () 2)>}  "
                            "  [-;; Add  | (defun f (x"
                            "one.-]      | )          "
                            "  (+ x [-1- |   {+;; Add "
                            "]))         | two.+}     "
                            "[<1 (defun  |   (+ x {+2+"
                            "g () 2)<]   | }))        "))))
  (check "side by side, lines the two share line up and tabs become spaces"
         (let ((base (format nil "a~%~Ab~%c~%" #\Tab))
               (target (format nil "a~%~Ab~%C~%" #\Tab)))
           (string= (render-body base (diff-source base target)
                                        :style :side-by-side :width 23 :context nil)
                    (format nil "~{~A~%~}"
                            '("a          | a         "
                              "        b  |         b "
                              "[-c-]      | {+C+}     ")))))
  (check "side by side, colour stands for the marks there too"
         (string= (escaped (render-body "(a)" (diff-source "(a)" "(b)")
                                               :style :side-by-side :width 13 :colour t))
                  (format nil "<ESC>[36m@@ -1 +1 @@<ESC>[0m~%(<ESC>[31ma<ESC>[0m)   | (<ESC>[32mb<ESC>[0m)  ~%")))
  (check "a replaced region that can't be read is shown as a diff of its lines"
         (string= (render-body "(f #?\"x
y
z\" w)" (diff-source "(f #?\"x
y
z\" w)" "(f #?\"x
Y
z\" w)") :context nil)
                  "(f #?\"x
[-y
-]{+Y
+}z\" w)"))
  (check "an empty text shows as nothing"
         (equal (list (render-body "" (diff-source "" "") :context nil)
                      (render-body "" (diff-source "" "")))
                '("" "")))
  (check "hunks whose context would touch are one"
         (let ((base (format nil "a~%b~%c~%d~%e~%f~%g~%")))
           (equal (list (render-body base (diff-source base (format nil "a~%B~%c~%D~%e~%f~%g~%"))
                                            :context 1)
                        (render-body base (diff-source base (format nil "a~%B~%c~%d~%E~%f~%g~%"))
                                            :context 1))
                  (list (format nil "@@ -1,5 +1,5 @@~%a~%[-b-]{+B+}~%c~%[-d-]{+D+}~%e~%")
                        (format nil "@@ -1,6 +1,6 @@~%a~%[-b-]{+B+}~%c~%d~%[-e-]{+E+}~%f~%")))))
  (check "the header counts the lines of each side, and a side with none is at line 0, as in diff -u"
         (let ((base (format nil "a~%b~%c~%d~%e~%f~%g~%")))
           (equal (list (render-body base (diff-source base (format nil "a~%b~%c~%(x~% y)~%e~%f~%g~%"))
                                            :context 1)
                        (render-body "" (diff-source "" (format nil "(a)~%")) :context 1)
                        (render-body (format nil "(a)~%") (diff-source (format nil "(a)~%") "") :context 1)
                        (render-body (format nil "(a ; c~%  b)~%")
                                            (diff-source (format nil "(a ; c~%  b)~%") (format nil "(a)~%"))
                                            :context 0)
                        (render-body (format nil "(a) ; c~%; d") (diff-source (format nil "(a) ; c~%; d") "(a)")
                                            :context 0))
                  (list (format nil "@@ -3,3 +3,4 @@~%c~%[-d-]{+(x~% y)+}~%e~%")
                        (format nil "@@ -0,0 +1,1 @@~%{+(a)+}~%")
                        (format nil "@@ -1,1 +0,0 @@~%[-(a)-]~%")
                        (format nil "@@ -1,2 +1,1 @@~%(a [-; c~%  b-])~%")
                        (format nil "@@ -1,2 +1,1 @@~%(a)[-; c~%; d-]~%")))))
  (check "lines end at a line feed, a carriage return or both, inline and side by side"
         (flet ((lines (end &rest texts)
                  ;; Not FORMAT's ~A: CLISP 2.49.93 writes a line feed of its
                  ;; own before a string that holds a carriage return.
                  (apply #'concatenate '(vector character) (loop for text in texts collect text collect end))))
           (let* ((crlf (format nil "~C~C" #\Return #\Linefeed))
                  (cr (string #\Return))
                  (both (list (lines crlf "a" "b" "c" "d") (lines crlf "a" "b" "X" "d")))
                  (alone (list (lines cr "a" "b" "c" "d") (lines cr "a" "b" "X" "d"))))
             (flet ((views (pair)
                      (let ((script (diff-source (first pair) (second pair))))
                        (list (render-body (first pair) script :context 1)
                              (render-body (first pair) script :style :side-by-side :width 21
                                                                      :context 0)))))
               (equal (list (views both) (views alone))
                      (list (list (concatenate '(vector character) (format nil "@@ -2,3 +2,3 @@~%")
                                               (lines crlf "b" "[-c-]{+X+}" "d"))
                                  (format nil "@@ -3 +3 @@~%[-c-]     | {+X+}    ~%"))
                            (list (concatenate '(vector character) (format nil "@@ -2,3 +2,3 @@~%")
                                               (lines cr "b" "[-c-]{+X+}" "d"))
                                  (format nil "@@ -3 +3 @@~%[-c-]     | {+X+}    ~%"))))))))
  (check "a dot that stays shows once, and one that moves is deleted and inserted"
         (equal (list (render-body "(a . b)" (diff-source "(a . b)" "(a . c)") :context nil)
                      (render-body "(a . b)" (diff-source "(a . b)" "(a b . c)") :context nil))
                '("(a . [-b-]{+c+})" "(a [-.-] b {+.+} {+c+})")))
  (check "a moved form shows its old comment where it leaves, and its new comment and what lands in it where it lands"
         (let ((base (format nil "(defun f () 1)~%; one~%(defun g () 2)~%"))
               (other (format nil "(defun f () a)~%(defun g ())~%")))
           (equal (list (render-body base (diff-source base (format nil "; two~%(defun g () 2)~%(defun f () 1)~%"))
                                            :context nil)
                        (render-body other (diff-source other (format nil "(defun g () b)~%(defun f () a)~%"))
                                            :context nil))
                  (list (format nil "{>1 {+; two+}~%(defun g () 2)>}~%(defun f () 1)~%[<1 [-; one-]~%(defun g () 2)<]~%")
                        (format nil "{>1 (defun g () {+b+})>}~%(defun f () a)~%[<1 (defun g ())<]~%")))))
  (check "side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"
         (let ((base (format nil "a~%b~%c~%")))
           (equal (list (render-body (format nil "(a)~%(b)~%")
                                            (diff-source (format nil "(a)~%(b)~%") (format nil "(x~% y)~%(b2)~%"))
                                            :style :side-by-side :width 21 :context nil)
                        (render-body base (diff-source base (format nil "a~%x~%b~%C~%"))
                                            :style :side-by-side :width 21 :context 0))
                  (list (format nil "([-a-])   | ({+x+}   ~%([-b-])   |  {+y+})  ~%          | ({+b2+}) ~%")
                        (format nil "@@ -1 +1 @@~%a         | a        ~%          | {+x+}    ~%@@ -3 +4 @@~%[-c-]     | {+C+}    ~%")))))
  (check "a hunk that ends without a line end gets one"
         (string= (render-body "(a)" (diff-source "(a)" "(b)"))
                  (format nil "@@ -1,1 +1,1 @@~%([-a-]{+b+})~%")))
  (check "side by side, a move shows its number where it starts, with the changes inside it"
         (let ((base (format nil "(defun f () 1)~%(defun g () 2)~%"))
               (target (format nil "(defun g () 3)~%(defun f () 1)~%")))
           (equal (list (render-body base (diff-source base target)
                                            :style :side-by-side :width 51 :context nil)
                        (escaped (render-body base (diff-source base target)
                                                     :style :side-by-side :width 51 :context nil
                                                     :colour t)))
                  (list (format nil "~{~A~%~}"
                                '("(defun f () 1)           | {>1 (defun g () {+3+})>}"
                                  "[<1 (defun g () [-2-])<] | (defun f () 1)          "))
                        (format nil "~{~A~%~}"
                                '("(defun f () 1)           | <ESC>[36m<1>(defun g () <ESC>[0m<ESC>[32m3<ESC>[0m<ESC>[36m)<ESC>[0m       "
                                  "<ESC>[36m<1>(defun g () <ESC>[0m<ESC>[31m2<ESC>[0m<ESC>[36m)<ESC>[0m        | (defun f () 1)          "))))))
  (check "side by side, layout is marked on its own side when asked for"
         (let ((base "(f (g 1) x)")
               (target (format nil "(f x~%   (g 2))")))
           (equal (list (render-body base (diff-source base target)
                                            :style :side-by-side :width 41 :context nil)
                        (render-body base (diff-source base target)
                                            :style :side-by-side :width 41 :context nil :layout t))
                  (list (format nil "~{~A~%~}"
                                '("(f (g [-1-]) [-x-]) | (f {+x+}           "
                                  "                    |    (g {+2+}))      "))
                        (format nil "~{~A~%~}"
                                '("(f[- -](g [-1-])[-  | (f{+ x+}           "
                                  "x-])                |                    "
                                  "                    | {+   +}(g {+2+}))  "))))))
  (check "side by side, blank lines and the shorter side are padded"
         (equal (list (render-body (format nil "(a~%~%b)") (diff-source (format nil "(a~%~%b)") (format nil "(a~%x~%y~%~%b)"))
                                          :style :side-by-side :width 21 :context nil)
                      (escaped (render-body (format nil "(a~%~%b c)")
                                                   (diff-source (format nil "(a~%~%b c)") (format nil "(a~%~%b)"))
                                                   :style :side-by-side :width 21 :context nil :colour t)))
                (list (format nil "~{~A~%~}"
                              '("(a        | (a       "
                                "          | {+x+}    "
                                "          | {+y+}    "
                                "          |          "
                                "b)        | b)       "))
                      (format nil "~{~A~%~}"
                              '("(a        | (a       "
                                "          |          "
                                "b <ESC>[31mc<ESC>[0m)      | b)       ")))))
  (check "a line diff of opaque regions shows lines added or taken at the end"
         (equal (list (render-body "(f #?\"x
y\" w)" (diff-source "(f #?\"x
y\" w)" "(f #?\"x
y
z\" w)") :context nil)
                      (render-body "(f #?\"x
y
z\" w)" (diff-source "(f #?\"x
y
z\" w)" "(f #?\"x
z\" w)") :context nil))
                '("(f #?\"x
[-y\" w-]{+y
z\" w+})" "(f #?\"x
[-y
-]z\" w)")))
  (check "side by side, two marks next to each other close and open in turn"
         (equal (list (render-body "((a 1) (b 2) c)" (diff-source "((a 1) (b 2) c)" "(c (b 2) (a 1))")
                                          :context nil :style :side-by-side :width 41)
                      (render-body "(x(q)(p))" (diff-source "(x(q)(p))" "((p) x)")
                                          :context nil :style :side-by-side :width 31))
                (list (format nil "~{~A~%~}"
                              '("((a 1) [<2 (b 2)<]  | ({>1 c>} {>2 (b 2)>"
                                "[<1 c<])            | } (a 1))           "))
                      (format nil "~{~A~%~}"
                              '("(x[-(q)-][<1 ( | ({>1 (p)>} x) "
                                "p)<])          |               ")))))
  (check "a tree that is not source signals a type error"
         (equal (list (type-error-datum-of
                       (lambda () (patch-source (make-node :source :trivia '(:end (5))) '())))
                      (type-error-datum-of
                       (lambda () (patch-source (make-node :source :trivia '(:end ((:whitespace)))) '())))
                      (type-error-datum-of
                       (lambda () (patch-source (make-node :source :trivia '(:end ((:whitespace 5)))) '())))
                      (type-error-datum-of
                       (lambda () (patch-source (make-node :source :children (list (make-node :symbol :label 'x)))
                                                '())))
                      (type-error-datum-of
                       (lambda () (patch-source "(a)" (source-script '(:insert nil (:at () 0)
                                                                        (:node :symbol "x" () :trivia (:before (5)))
                                                                        nil (:provenance nil :node 1 nil)))))))
                '(5 (:whitespace) (:whitespace 5) x 5)))
  (check "to a stream, it writes the view and returns nil"
         (let* ((script (diff-source "(a)" "(b)"))
                (value :none)
                (text (with-output-to-string (out nil :element-type 'character)
                        (setf value (render-source-diff "(a)" script :stream out :context nil)))))
           (equal (list text value)
                  (list (format nil "Compared as Common Lisp at level 1 (layout): 1 replacement.~%([-a-]{+b+})")
                        nil))))
  (check "render-source-diff checks its arguments"
         (equal (list (type-error-datum-of (lambda () (render-body "a" '() :style :wide)))
                      (type-error-datum-of (lambda () (render-body "a" '() :context -1)))
                      (type-error-datum-of (lambda () (render-body "a" '() :width 2))))
                '(:wide -1 2))))

;;; SOURCE-CHANGES.

(define-group source-changes
  (check "each change is a kind, the ranges of both sides and a move number"
         (equal (listed-changes *render-base* (diff-source *render-base* *render-target*))
                '((:kind :move :base (38 52 4 0 4 14) :target (0 14 1 0 1 14) :group (:move 1) :level 1)
                  (:kind :comment :base (15 26 2 2 2 13) :target (30 41 3 2 3 13) :group nil :level 1)
                  (:kind :replace :base (34 35 3 7 3 8) :target (49 50 4 7 4 8) :group nil :level 1))))
  (check "with layout, changes of white space are listed too"
         (equal (mapcar (lambda (change) (getf change :kind))
                        (listed-changes *render-base* (diff-source *render-base* *render-target*)
                                        :layout t))
                '(:move :layout :comment :replace :layout)))
  (check "a delete is listed for each stretch it takes, without what moves out of it"
         (let ((base "(a (b (c d) e) f)"))
           (equal (listed-changes base (diff-source base "(a (c d) f)"))
                  '((:kind :move :base (6 11 1 6 1 11) :target (3 8 1 3 1 8) :group (:move 1) :level 1)
                    (:kind :delete :base (3 5 1 3 1 5) :target nil :group nil :level 1)
                    (:kind :delete :base (11 14 1 11 1 14) :target nil :group nil :level 1)))))
  (check "an insert is listed for each stretch it adds"
         (let ((base "(a b c)"))
           (equal (listed-changes base (diff-source base "(a b (x c) y)"))
                  '((:kind :insert :base nil :target (5 7 1 5 1 7) :group nil :level 1)
                    (:kind :insert :base nil :target (9 10 1 9 1 10) :group nil :level 1)
                    (:kind :move :base (5 6 1 5 1 6) :target (8 9 1 8 1 9) :group (:move 1) :level 1)
                    (:kind :insert :base nil :target (11 12 1 11 1 12) :group nil :level 1)))))
  (check "ranges count code points and lines end at a line feed, a carriage return or both"
         (let* ((base (format nil "(a~C~Cb~Cc ~A)" #\Return #\Linefeed #\Return
                              (string-of-code-points #x1D465)))
                (target (format nil "(a~C~Cb~Cc d)" #\Return #\Linefeed #\Return)))
           (equal (listed-changes base (diff-source base target))
                  '((:kind :replace :base (8 9 3 2 3 3) :target (8 9 3 2 3 3) :group nil :level 1)))))
  (check "a space put in between two neighbours is listed as layout"
         (equal (listed-changes "#| c |#" (without-trivia-edits (diff-source "#| c |#" "'x #| c |#")) :layout t)
                '((:kind :insert :base nil :target (0 2 1 0 1 2) :group nil :level 1)
                  (:kind :layout :base nil :target (2 3 1 2 1 3) :group nil :level 1))))
  (check "a dot taken away is listed as a delete, and one put in as an insert"
         (equal (listed-changes "(a . b)" (diff-source "(a . b)" "(a b . c)"))
                '((:kind :delete :base (3 4 1 3 1 4) :target nil :group nil :level 1)
                  (:kind :insert :base nil :target (5 6 1 5 1 6) :group nil :level 1)
                  (:kind :insert :base nil :target (7 8 1 7 1 8) :group nil :level 1))))
  (check "the changed comment of a moved form is one change, with both sides"
         (let ((base (format nil "(defun f () 1)~%; one~%(defun g () 2)~%")))
           (equal (listed-changes base (diff-source base (format nil "; two~%(defun g () 2)~%(defun f () 1)~%")))
                  '((:kind :comment :base (15 20 2 0 2 5) :target (0 5 1 0 1 5) :group nil :level 1)
                    (:kind :move :base (15 35 2 0 3 14) :target (0 20 1 0 2 14) :group (:move 1) :level 1)))))
  (check "source-changes checks its arguments"
         (equal (type-error-datum-of (lambda () (source-changes 3 '()))) 3)))

;;; Properties, as seeded trials.

(define-group source-diff-properties
  (check-trials "trials: patching with (diff-source a b) gives b exactly"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (string= (quietly #'patch-source a (quietly #'diff-source a b)) b)))
  ;; No pool of the generator holds the text of a mark, such as [- or +}.
  (check-trials "trials: with layout, the plain inline view holds both texts, and without, the target but for white space"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (let* ((script (quietly #'diff-source a b))
             (shown (quietly #'render-body a script :context nil :layout t))
             (hidden (quietly #'render-body a script :context nil)))
        (equal (list (strip-view shown :base) (strip-view shown :target)
                     (without-space (strip-view hidden :target)))
               (list a b (without-space b))))))
  (check "the test of marks that hug tells them from marks that start with white space"
         (equal (mapcar #'marks-hug-p '("[- a-]" "{+
a+}" "[<1  x<]" "{>12 x>}" "[-a-] {+b+}" "[<x"))
                '(nil nil nil t t t)))
  (check-trials "trials: without layout, no mark starts with white space"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (marks-hug-p (quietly #'render-body a (quietly #'diff-source a b) :context nil))))
  (check-trials "trials: what no change covers is the same text in both"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (let ((changes (quietly #'source-changes a (quietly #'diff-source a b) :layout t)))
        (string= (unchanged-text a (mapcar (lambda (change) (getf change :base)) changes))
                 (unchanged-text b (mapcar (lambda (change) (getf change :target)) changes))))))
  (check-trials "trials: every range's lines and columns agree with its offsets"
      (rng size :count 200 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (every (lambda (change)
               (equal (list (range-agrees-p a (getf change :base))
                            (range-agrees-p b (getf change :target)))
                      '(t t)))
             (quietly #'source-changes a (quietly #'diff-source a b) :layout t))))
  (check-trials "trials: part of a script patches to text that reads as the tree apply-edits makes"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (multiple-value-bind (script tree) (quietly #'diff-source a b)
        (let* ((edits (random-subset rng (script-edits script)))
               (made (apply-edits tree edits)))
          ;; A byte order mark that a part of a script leaves inside
          ;; the text is no longer trivia when read again.
          (let ((patched (quietly #'patch-source a edits)))
            (or (not (without-opaque-or-dots-p made))
                (find (code-char #xFEFF) patched :start (min 1 (length patched)))
                (node-equal (quietly #'read-source patched) made)))))))
  (check-trials "trials: definitions in another order give only moves and trivia edits"
      (rng size :count 100 :max-size 12)
    (let* ((names (loop for i below (1+ size) collect (format nil "f~D" i)))
           (bodies (loop for i below (1+ size) collect (format nil "(+ x ~D)" i)))
           (order (shuffled rng (loop for i below (1+ size) collect i)))
           (base (definitions-text names bodies))
           (target (definitions-text (mapcar (lambda (i) (nth i names)) order)
                                     (mapcar (lambda (i) (nth i bodies)) order)))
           (script (diff-source base target)))
      (all-true (every (lambda (edit) (member (edit-kind edit) '(:move :trivia)))
                       (script-edits script))
                (string= (patch-source base script) target)))))

;;; The generator of source pairs.

(define-group source-pair-generator
  (check "random-source-pair gives two descriptions of source, the second most often edited"
         (let ((pairs (loop for seed below 50
                            collect (multiple-value-list (random-source-pair (make-rng seed) 20)))))
           (equal (list (every (lambda (pair) (eq (first (first pair)) :source)) pairs)
                        (every (lambda (pair) (eq (first (second pair)) :source)) pairs)
                        (> (count-if-not (lambda (pair) (equal (first pair) (second pair))) pairs) 25))
                  '(t t t))))
  (check "the texts of its pairs read without fail and round-trip"
         (every #'identity
                (loop for seed below 200
                      append (mapcar (lambda (description)
                                       (quietly #'round-trip-p (source-text description)))
                                     (multiple-value-list
                                      (random-source-pair (make-rng seed) 30))))))
  (check "with standard, the target's top-level forms are what cl:read reads"
         (every #'identity
                (loop for seed below 100
                      collect (let ((target (nth-value 1 (random-source-pair (make-rng seed) 20
                                                                             :standard t))))
                                (= (length (read-all (source-text target)))
                                   (length (third target))))))))

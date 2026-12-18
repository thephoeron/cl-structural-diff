;;;; tests/source-diff.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of milestone 5: the key hook and the :TRIVIA edit of the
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

(defparameter *marks* '("[-" "-]" "{+" "+}" "[<" "<]" "{>" ">}")
  "The texts that start or end a mark of the plain inline view.")

(defun strip-view (view side)
  "The text of SIDE, :BASE or :TARGET, in VIEW, a plain inline view: the
marks taken away, with the text of the other side's marks."
  (let ((out (make-string-output-stream))
        (stack '())
        (i 0)
        (n (length view)))
    (flet ((at (mark)
             (and (<= (+ i (length mark)) n) (string= mark view :start2 i :end2 (+ i (length mark))))))
      (loop while (< i n)
            do (cond ((at "[-") (push :base stack) (incf i 2))
                     ((at "{+") (push :target stack) (incf i 2))
                     ((and (or (at "[<") (at "{>")) (< (+ i 2) n) (digit-char-p (char view (+ i 2))))
                      (push (if (at "[<") :base :target) stack)
                      (incf i 2)
                      (loop while (digit-char-p (char view i)) do (incf i))
                      (incf i))
                     ((or (at "-]") (at "+}") (at "<]") (at ">}"))
                      (pop stack)
                      (incf i 2))
                     (t
                      (unless (member (if (eq side :base) :target :base) stack)
                        (write-char (char view i) out))
                      (incf i)))))
    (get-output-stream-string out)))

(defun marks-free-p (&rest texts)
  "True if none of TEXTS holds a text that starts or ends a mark."
  (notany (lambda (text) (some (lambda (mark) (search mark text)) *marks*)) texts))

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
  (apply #'concatenate 'string (unchanged-stretches text ranges)))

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
               (all-true (not (edits-overlap-p trivia move))
                         (not (edits-overlap-p move trivia))
                         (equal (node-trivia (aref (node-children (apply-edits base (list move trivia))) 0))
                                '(:before ((:whitespace " "))))))
        (check "two :trivia edits of one node overlap, and so do a :trivia edit and a delete of it"
               (all-true (edits-overlap-p trivia other-trivia)
                         (edits-overlap-p trivia delete)
                         (edits-overlap-p delete inner)))
        (check "apply-edits refuses a :trivia edit of no node, twice on one node, or on what is deleted"
               (equal (list (edit-error-reason-of (lambda () (apply-edits base (list (hand-edit :trivia '(5) nil)))))
                            (edit-error-reason-of (lambda () (apply-edits base (list trivia other-trivia))))
                            (edit-error-reason-of (lambda () (apply-edits base (list delete trivia))))
                            (edit-error-reason-of (lambda () (apply-edits base (list delete inner)))))
                      '(:no-such-node :twice :inside-removed :inside-removed)))))))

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
                                   "(defmethod (setf m) :before :after (v (o point)) v)"))
                '(("DEFMETHOD" "M" (":AROUND") ("CIRCLE" "T"))
                  ("DEFMETHOD" "M" () ("(EQL :A)" "T"))
                  ("DEFMETHOD" "M" () ("T"))
                  ("DEFMETHOD" "(SETF M)" (":BEFORE" ":AFTER") ("T" "POINT")))))
  (check "in-package is keyed by its argument"
         (equal (mapcar #'key-of '("(in-package :foo)" "(IN-PACKAGE #:foo)"))
                '(("IN-PACKAGE" ":FOO") ("IN-PACKAGE" "#:FOO"))))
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
  (check "patch-source refuses a script that doesn't fit its base"
         (equal (list (edit-error-reason-of
                       (lambda () (patch-source "(a)" (diff-source "(a b c)" "(a c)"))))
                      (type-error-datum-of (lambda () (patch-source 'x '()))))
                '(:no-such-node x))))

;;; RENDER-SOURCE-DIFF.

(defparameter *render-base* (format nil "(defun f (x)~%  ;; Add one.~%  (+ x 1))~%(defun g () 2)~%"))
(defparameter *render-target* (format nil "(defun g () 2)~%(defun f (x)~%  ;; Add two.~%  (+ x 2))~%"))

(defun render (&rest keys)
  (apply #'render-source-diff *render-base* (diff-source *render-base* *render-target*) keys))

(defun escaped (string)
  "STRING with each escape character written as <ESC>."
  (with-output-to-string (out)
    (loop for char across string
          do (if (= (char-code char) 27)
                 (write-string "<ESC>" out)
                 (write-char char out)))))

(define-group source-rendering
  (check "the inline view marks deletions, insertions and the two ends of a move"
         (string= (render :context nil)
                  (format nil "{>1 (defun g () 2)>}~%(defun f (x)[-~%  ;; Add one.~%  -]{+~%  ;; Add two.~%  +}(+ x [-1-]{+2+}))[<1 (defun g () 2)<]~%")))
  (check "with layout, changes of white space are marked too"
         (string= (render :context nil :layout t)
                  (format nil "{>1 (defun g () 2)>}{+~%+}(defun f (x)[-~%  ;; Add one.~%  -]{+~%  ;; Add two.~%  +}(+ x [-1-]{+2+}))[<1 [-~%-](defun g () 2)<]~%")))
  (check "with context, the view is in hunks under a header of lines and counts"
         (let ((base (format nil "a~%b~%c~%d~%e~%f~%g~%"))
               (target (format nil "a~%b~%c~%D~%e~%f~%g~%")))
           (equal (list (render-source-diff base (diff-source base target) :context 1)
                        (render-source-diff base (diff-source base target) :context 0))
                  (list (format nil "@@ -3,3 +3,3 @@~%c~%[-d-]{+D+}~%e~%")
                        (format nil "@@ -4,1 +4,1 @@~%[-d-]{+D+}~%")))))
  (check "changes far apart make hunks of their own"
         (let ((base (format nil "a~%b~%c~%d~%e~%f~%g~%"))
               (target (format nil "A~%b~%c~%d~%e~%f~%G~%")))
           (string= (render-source-diff base (diff-source base target) :context 1)
                    (format nil "@@ -1,2 +1,2 @@~%[-a-]{+A+}~%b~%@@ -6,2 +6,2 @@~%f~%[-g-]{+G+}~%"))))
  (check "with colour, ANSI colours stand for the marks, and stop at line ends"
         (string= (escaped (render :context nil :colour t))
                  (format nil "<ESC>[36m<1>(defun g () 2)<ESC>[0m~%(defun f (x)~%<ESC>[31m  ;; Add one.<ESC>[0m~%<ESC>[31m  <ESC>[0m~%<ESC>[32m  ;; Add two.<ESC>[0m~%<ESC>[32m  <ESC>[0m(+ x <ESC>[31m1<ESC>[0m<ESC>[32m2<ESC>[0m))<ESC>[36m<1>(defun g () 2)<ESC>[0m~%")))
  (check "side by side, the base is on the left and the target on the right"
         (string= (render :style :side-by-side :width 61 :context nil)
                  (format nil "~{~A~%~}"
                          '("(defun f (x)                  | {>1 (defun g () 2)>}         "
                            "[-  ;; Add one.-]             | (defun f (x)                 "
                            "[-  -](+ x [-1-]))            | {+  ;; Add two.+}            "
                            "[<1 (defun g () 2)<]          | {+  +}(+ x {+2+}))           "))))
  (check "side by side, long lines wrap within their column"
         (string= (render :style :side-by-side :width 25 :context 0)
                  (format nil "~{~A~%~}"
                          '("@@ -1 +1 @@"
                            "(defun f (x | {>1 (defun "
                            ")           | g () 2)>}  "
                            "[-  ;; Add  | (defun f (x"
                            "one.-]      | )          "
                            "[-  -](+ x  | {+  ;; Add "
                            "[-1-]))     | two.+}     "
                            "[<1 (defun  | {+  +}(+ x "
                            "g () 2)<]   | {+2+}))    "))))
  (check "side by side, lines the two share line up and tabs become spaces"
         (let ((base (format nil "a~%~Ab~%c~%" #\Tab))
               (target (format nil "a~%~Ab~%C~%" #\Tab)))
           (string= (render-source-diff base (diff-source base target)
                                        :style :side-by-side :width 23 :context nil)
                    (format nil "~{~A~%~}"
                            '("a          | a         "
                              "        b  |         b "
                              "[-c-]      | {+C+}     ")))))
  (check "side by side, colour stands for the marks there too"
         (string= (escaped (render-source-diff "(a)" (diff-source "(a)" "(b)")
                                               :style :side-by-side :width 13 :colour t))
                  (format nil "<ESC>[36m@@ -1 +1 @@<ESC>[0m~%(<ESC>[31ma<ESC>[0m)   | (<ESC>[32mb<ESC>[0m)  ~%")))
  (check "a replaced region that can't be read is shown as a diff of its lines"
         (string= (render-source-diff "(f #?\"x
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
  (check "to a stream, it writes the view and returns nil"
         (let ((script (diff-source "(a)" "(b)")))
           (equal (multiple-value-list
                   (with-output-to-string (out)
                     (render-source-diff "(a)" script :stream out :context nil)))
                  '("([-a-]{+b+})"))))
  (check "render-source-diff checks its arguments"
         (equal (list (type-error-datum-of (lambda () (render-source-diff "a" '() :style :wide)))
                      (type-error-datum-of (lambda () (render-source-diff "a" '() :context -1)))
                      (type-error-datum-of (lambda () (render-source-diff "a" '() :width 2))))
                '(:wide -1 2))))

;;; SOURCE-CHANGES.

(define-group source-changes
  (check "each change is a kind, the ranges of both sides and a move number"
         (equal (source-changes *render-base* (diff-source *render-base* *render-target*))
                '((:kind :move :base (37 52 3 10 4 14) :target (0 14 1 0 1 14) :move 1)
                  (:kind :comment :base (12 29 1 12 3 2) :target (27 44 2 12 4 2) :move nil)
                  (:kind :replace :base (34 35 3 7 3 8) :target (49 50 4 7 4 8) :move nil))))
  (check "with layout, changes of white space are listed too"
         (equal (mapcar (lambda (change) (getf change :kind))
                        (source-changes *render-base* (diff-source *render-base* *render-target*)
                                        :layout t))
                '(:move :layout :comment :replace :layout)))
  (check "a delete is listed for each stretch it takes, without what moves out of it"
         (let ((base "(a (b (c d) e) f)"))
           (equal (source-changes base (diff-source base "(a (c d) f)"))
                  '((:kind :move :base (5 11 1 5 1 11) :target (2 8 1 2 1 8) :move 1)
                    (:kind :delete :base (2 5 1 2 1 5) :target nil :move nil)
                    (:kind :delete :base (11 14 1 11 1 14) :target nil :move nil)))))
  (check "an insert is listed for each stretch it adds"
         (let ((base "(a b c)"))
           (equal (source-changes base (diff-source base "(a b (x c) y)"))
                  '((:kind :insert :base nil :target (4 7 1 4 1 7) :move nil)
                    (:kind :insert :base nil :target (9 10 1 9 1 10) :move nil)
                    (:kind :move :base (4 6 1 4 1 6) :target (7 9 1 7 1 9) :move 1)
                    (:kind :insert :base nil :target (10 12 1 10 1 12) :move nil)))))
  (check "ranges count code points and lines end at a line feed, a carriage return or both"
         (let* ((base (format nil "(a~C~Cb~Cc ~A)" #\Return #\Linefeed #\Return
                              (string-of-code-points #x1D465)))
                (target (format nil "(a~C~Cb~Cc d)" #\Return #\Linefeed #\Return)))
           (equal (source-changes base (diff-source base target))
                  '((:kind :replace :base (8 9 3 2 3 3) :target (8 9 3 2 3 3) :move nil)))))
  (check "source-changes checks its arguments"
         (equal (type-error-datum-of (lambda () (source-changes 3 '()))) 3)))

;;; Properties, as seeded trials.

(define-group source-diff-properties
  (check-trials "trials: patching with (diff-source a b) gives b exactly"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (string= (quietly #'patch-source a (quietly #'diff-source a b)) b)))
  (check-trials "trials: the plain inline view holds both texts, and the target with layout hidden"
      (rng size :count 300 :max-size 40)
    (multiple-value-bind (a b) (pair-texts rng size)
      (or (not (marks-free-p a b))
          (let* ((script (quietly #'diff-source a b))
                 (shown (quietly #'render-source-diff a script :context nil :layout t))
                 (hidden (quietly #'render-source-diff a script :context nil)))
            (all-true (string= (strip-view shown :base) a)
                      (string= (strip-view shown :target) b)
                      (string= (strip-view hidden :target) b))))))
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
               (and (range-agrees-p a (getf change :base))
                    (range-agrees-p b (getf change :target))))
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
  (check "random-source-pair gives a description and an edit of it"
         (let ((differ 0))
           (dotimes (seed 50 (> differ 25))
             (multiple-value-bind (a b) (random-source-pair (make-rng seed) 20)
               (when (eq (first a) :source)
                 (unless (equal a b)
                   (incf differ)))))))
  (check "the texts of its pairs read without fail and round-trip"
         (loop for seed below 200
               always (multiple-value-bind (a b) (random-source-pair (make-rng seed) 30)
                        (and (quietly #'round-trip-p (source-text a))
                             (quietly #'round-trip-p (source-text b))))))
  (check "with standard, its texts read with cl:read as the descriptions say"
         (loop for seed below 100
               always (multiple-value-bind (a b) (random-source-pair (make-rng seed) 20 :standard t)
                        (declare (ignore a))
                        (= (length (read-all (source-text b)))
                           (length (third b)))))))

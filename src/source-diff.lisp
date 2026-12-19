;;;; src/source-diff.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The source diff: diffing Common Lisp source, patching it, and showing
;;;; a diff of it as text or as ranges.
;;;;
;;;;   TOP-LEVEL-KEY     the key of a top-level form, such as DEFUN FOO
;;;;   DIFF-SOURCE       DIFF on two texts, with the keys and :TRIVIA edits
;;;;   PATCH-SOURCE      the text a script makes of a base text
;;;;   RENDER-SOURCE-DIFF  the text view, inline or side by side
;;;;   SOURCE-CHANGES    the changed ranges as data
;;;;
;;;; The last three all work from one view of a script on its base: a list
;;;; of segments of text, each with the styles it is shown in and the
;;;; change it belongs to.  A style is a pair (kind . number).  The kinds
;;;; :DELETE, :MOVE-FROM and :LAYOUT-OLD are text of the base only, and
;;;; :INSERT, :MOVE-TO and :LAYOUT-NEW text of the target only; a segment
;;;; with no style is in both.  Styles nest, innermost first, so a delete
;;;; inside a move that lands is (:delete (:move-to . 1)) and is in
;;;; neither.  The base text is the segments with no style of the target
;;;; only, and the patched text the segments with no style of the base
;;;; only.  So the text view, the ranges and the patch can't disagree.
;;;;
;;;; A node that a script keeps in place is shown with both sides of the
;;;; changes inside it.  A node that is deleted, replaced, or moved away is
;;;; shown as the base has it, with the changes the base side sees inside
;;;; it; a node that lands somewhere is shown as the target has it.

(in-package #:cl-structural-diff/source-diff)

;;; Keys.

(defun fold-token (label)
  "LABEL, the text of a symbol token, with the escapes of CLHS 2.1.4
taken away and the unescaped letters a to z made upper case, as the
standard reader does with readtable case :UPCASE.  Two values: that text,
and the index in it after the last unescaped package marker, or 0."
  (let ((out (make-string-output-stream))
        (escaped nil)
        (count 0)
        (after-marker 0)
        (index 0)
        (length (length label)))
    (loop while (< index length)
          do (let ((char (char label index)))
               (cond ((char= char #\|)
                      (setf escaped (not escaped)))
                     ((and (char= char #\\) (< (1+ index) length))
                      (incf index)
                      (write-char (char label index) out)
                      (incf count))
                     (escaped
                      (write-char char out)
                      (incf count))
                     (t
                      (write-char (if (char<= #\a char #\z) (char-upcase char) char) out)
                      (incf count)
                      (when (char= char #\:)
                        (setf after-marker count)))))
             (incf index))
    (values (get-output-stream-string out) after-marker)))

(defun canonical (node)
  "The text of NODE with its trivia left out, one space between children,
and every symbol token folded by FOLD-TOKEN."
  (with-output-to-string (out)
    (labels ((walk (node)
               (let ((label (node-label node))
                     (children (node-children node)))
                 (case (node-kind node)
                   (:symbol (write-string (fold-token label) out))
                   ((:list :dotted-list :vector)
                    (write-string (or label "(") out)
                    (loop for child across children
                          for index from 0
                          do (when (plusp index)
                               (write-char #\Space out))
                             (when (and (eq (node-kind node) :dotted-list)
                                        (= index (1- (length children))))
                               (write-string ". " out))
                             (walk child))
                    (write-char #\) out))
                   (t
                    (when label
                      (write-string label out))
                    (loop for child across children
                          for index from 0
                          do (when (plusp index)
                               (write-char #\Space out))
                             (walk child)))))))
      (walk node))))

(defun operator-name (node)
  "The folded name, without its package prefix, of the symbol NODE."
  (multiple-value-bind (text after) (fold-token (node-label node))
    (subseq text after)))

(defun method-key (children)
  "The rest of the key of a DEFMETHOD form whose children are CHILDREN: its
qualifiers and its specializers, each as a list of texts."
  (let ((qualifiers '())
        (specializers '()))
    (loop for index from 2 below (length children)
          for child = (aref children index)
          do (if (member (node-kind child) '(:list :dotted-list))
                 (progn
                   (loop for parameter across (node-children child)
                         do (cond ((and (eq (node-kind parameter) :symbol)
                                        (char= (char (node-label parameter) 0) #\&))
                                   (return))
                                  ((and (eq (node-kind parameter) :list)
                                        (= (length (node-children parameter)) 2))
                                   (push (canonical (aref (node-children parameter) 1))
                                         specializers))
                                  (t
                                   (push "T" specializers))))
                   (return))
                 (push (canonical child) qualifiers)))
    (list (nreverse qualifiers) (nreverse specializers))))

(defun form-key (node)
  "The key of NODE, a form, without guards, or NIL."
  (let ((children (node-children node)))
    (when (and (eq (node-kind node) :list)
               (>= (length children) 2)
               (eq (node-kind (aref children 0)) :symbol))
      (let ((operator (operator-name (aref children 0)))
            (name (aref children 1)))
        (cond ((string= operator "IN-PACKAGE")
               (list operator (canonical name)))
              ((and (>= (length operator) 3)
                    (string= operator "DEF" :end1 3)
                    (member (node-kind name) '(:symbol :list)))
               (list* operator (canonical name)
                      (and (string= operator "DEFMETHOD")
                           (method-key children)))))))))

(defun top-level-key (node)
  "The key of NODE, a top-level form of a tree READ-SOURCE made, or NIL
when it has none.  A list whose operator's name starts with DEF, such as
DEFUN, DEFCLASS, DEFINE-CONDITION or DEFSYSTEM, is keyed by its operator
and the name after it; a DEFMETHOD by its qualifiers and its required
parameter specializers as well; and IN-PACKAGE by its argument.  Each #+
or #- around the form comes first in the key, with its feature
expression.  Symbol tokens are folded as the standard reader would fold
them, so FOO, foo and |FOO| are one name, and the operator loses its
package prefix.  Trivia is left out.  DIFF-SOURCE pairs forms with the
same key before anything else."
  (check-node node)
  (let ((guards '()))
    (loop while (and (eq (node-kind node) :reader-conditional)
                     (= (length (node-children node)) 2))
          do (push (list (node-label node) (canonical (aref (node-children node) 0))) guards)
             (setf node (aref (node-children node) 1)))
    (let ((key (form-key node)))
      (and key (append (nreverse guards) key)))))

;;; DIFF-SOURCE.

(defun source-tree (object)
  "OBJECT, a string or a tree of kind :SOURCE, as a tree of source."
  (cond ((stringp object) (read-source object))
        ((and (typep object 'node) (eq (node-kind object) :source)) object)
        (t (error 'structural-diff-type-error :datum object
                                              :expected-type '(or string node)))))

(defun diff-source (base target &rest keys &key &allow-other-keys)
  "The edit script that makes the source BASE into the source TARGET, each
a string or a tree READ-SOURCE made.  It is DIFF with the definition
:COMMON-LISP, the top-level forms paired first by TOP-LEVEL-KEY, and
:TRIVIA edits, so that PATCH-SOURCE gives the target text exactly.  KEYS
are passed on to DIFF and come first.  Three values: the script, the tree
of BASE and the tree of TARGET."
  (let ((base (source-tree base))
        (target (source-tree target)))
    (values (apply #'diff base target
                   (append keys (list :definition :common-lisp
                                      :key #'top-level-key
                                      :trivia t)))
            base target)))

;;; Code points and lines.

(defun code-point-length (string)
  "The number of code points in STRING."
  (let ((count 0)
        (index 0)
        (length (length string)))
    (loop while (< index length)
          do (setf index (nth-value 1 (code-point-at string index length)))
             (incf count))
    count))

(defun line-end-at (string index)
  "The length of the line end at INDEX in STRING, 0 when there is none: 2
for a carriage return and a line feed, 1 for either alone."
  (let ((char (char string index)))
    (cond ((char= char #\Linefeed) 1)
          ((char/= char #\Return) 0)
          ((and (< (1+ index) (length string)) (char= (char string (1+ index)) #\Linefeed)) 2)
          (t 1))))

(defun ranger (text)
  "A function of two code point offsets into TEXT that gives the source
range between them: the two offsets, then the line and column of each."
  (let ((starts (line-starts text (code-point-offsets text))))
    (flet ((place (offset)
             (let ((low 0)
                   (high (1- (length starts))))
               (loop while (< low high)
                     do (let ((middle (ceiling (+ low high) 2)))
                          (if (<= (aref starts middle) offset)
                              (setf low middle)
                              (setf high (1- middle)))))
               (values (1+ low) (- offset (aref starts low))))))
      (lambda (start end)
        (multiple-value-bind (start-line start-column) (place start)
          (multiple-value-bind (end-line end-column) (place end)
            (list start end start-line start-column end-line end-column)))))))

;;; The view.

(defstruct (segment (:constructor make-segment (text styles change)) (:copier nil)
                    (:predicate nil))
  "A piece of the view: TEXT, the STYLES it is shown in, innermost first,
and the CHANGE it belongs to, or NIL."
  text styles change)

(defun base-only-p (kind)
  (member kind '(:delete :move-from :layout-old :space-old)))

(defun target-only-p (kind)
  (member kind '(:insert :move-to :layout-new)))

(defun in-base-p (segment)
  "True if SEGMENT is text of the base."
  (notany (lambda (style) (target-only-p (car style))) (segment-styles segment)))

(defun in-target-p (segment)
  "True if SEGMENT is text of the target."
  (notany (lambda (style) (base-only-p (car style))) (segment-styles segment)))

(defvar *segments* '()
  "The segments of the view being made, last first.")

(defun put (text styles change)
  "Add TEXT to the view, shown in STYLES, as part of CHANGE."
  (when (plusp (length text))
    (push (make-segment text styles change) *segments*)))

(defun pieces-text (pieces)
  "The text of PIECES, a list of pieces of trivia."
  (with-output-to-string (out)
    (dolist (piece pieces)
      (unless (and (consp piece) (consp (cdr piece)) (stringp (second piece)))
        (error 'structural-diff-type-error :datum piece
                                           :expected-type '(cons keyword (cons string))))
      (write-string (second piece) out))))

(defun layout-only-p (old new)
  "True if the pieces of trivia OLD and NEW differ in white space only."
  (flet ((others (pieces)
           (remove :whitespace pieces :key #'first)))
    (equal (others old) (others new))))

(defun token-end-p (char)
  "True if a token could go on after CHAR."
  (not (or (member char '(#\( #\) #\' #\; #\" #\` #\,))
           (member char '(#\Space #\Tab #\Linefeed #\Return #\Page)))))

(defvar *state* nil
  "The tables of the script being viewed: a property list of :REMOVED,
:LANDINGS, :RETRIVIA, :NUMBERS and :CHANGES.")

(defun state (key)
  (getf *state* key))

(defun trivia-change (edit part layout)
  "The change for the PART of the trivia that EDIT, a :TRIVIA edit, gives:
the same object each time, a list (:trivia kind), whose kind is :LAYOUT
when LAYOUT is true and :COMMENT otherwise."
  (let ((table (state :changes)))
    (or (gethash (cons edit part) table)
        (setf (gethash (cons edit part) table) (list :trivia (if layout :layout :comment))))))

(defun leading-count (pieces)
  "How many pieces of white space PIECES starts with."
  (loop for piece in pieces
        while (and (consp piece) (eq (first piece) :whitespace))
        count t))

(defun trailing-count (pieces)
  "How many pieces of white space PIECES ends with."
  (leading-count (reverse pieces)))

(defun put-space (pieces styles style)
  "Show PIECES, white space, in STYLES with STYLE, a layout style, as a
change of layout of its own."
  (put (pieces-text pieces) (cons (list style) styles) (list :space)))

(defun put-trivia (part old new edit mode styles change &optional skip-leading)
  "Show the PART of the trivia of a node, OLD in the base and NEW in the
target, by MODE: :OLD shows the base side, :NEW the target side, and
:KEPT both.  With SKIP-LEADING, the white space each side starts with is
left out: it is shown outside a mark.  Where the two differ in their
comments, what they share at either end is shown once, the white space
at either end of the rest is layout, and only what is between is marked,
so that a mark holds the comments and never starts with white space."
  (let ((old-pieces (getf old part))
        (new-pieces (getf new part)))
    (when skip-leading
      (setf old-pieces (nthcdr (leading-count old-pieces) old-pieces)
            new-pieces (nthcdr (leading-count new-pieces) new-pieces)))
    (cond ((equal old-pieces new-pieces)
           (put (pieces-text old-pieces) styles change))
          ;; Only a :TRIVIA edit, EDIT, makes the two differ.
          ((layout-only-p old-pieces new-pieces)
           (let ((change (trivia-change edit part t)))
             (unless (eq mode :new)
               (put (pieces-text old-pieces) (cons (list :layout-old) styles) change))
             (unless (eq mode :old)
               (put (pieces-text new-pieces) (cons (list :layout-new) styles) change))))
          (t
           (let* ((change (trivia-change edit part nil))
                  (head (or (mismatch old-pieces new-pieces :test #'equal) 0))
                  (old-rest (nthcdr head old-pieces))
                  (new-rest (nthcdr head new-pieces))
                  (tail (loop for a in (reverse old-rest)
                              for b in (reverse new-rest)
                              while (equal a b)
                              count t))
                  (old-middle (butlast old-rest tail))
                  (new-middle (butlast new-rest tail)))
             (flet ((parts (pieces)
                      ;; The white space at the start, the rest up to the
                      ;; white space at the end, and that.
                      (let* ((lead (leading-count pieces))
                             (trail (min (trailing-count pieces) (- (length pieces) lead))))
                        (list (subseq pieces 0 lead)
                              (subseq pieces lead (- (length pieces) trail))
                              (subseq pieces (- (length pieces) trail))))))
               (destructuring-bind (old-lead old-core old-trail) (parts old-middle)
                 (destructuring-bind (new-lead new-core new-trail) (parts new-middle)
                   (put (pieces-text (subseq old-pieces 0 head)) styles nil)
                   (unless (eq mode :new)
                     (put-space old-lead styles :layout-old))
                   (unless (eq mode :old)
                     (put-space new-lead styles :layout-new))
                   (unless (eq mode :new)
                     (put (pieces-text old-core) (cons (list :delete) styles) change))
                   (unless (eq mode :old)
                     (put (pieces-text new-core) (cons (list :insert) styles) change))
                   (unless (eq mode :new)
                     (put-space old-trail styles :layout-old))
                   (unless (eq mode :old)
                     (put-space new-trail styles :layout-new))
                   (put (pieces-text (last old-rest tail)) styles nil)))))))))

(defun gap-mark (styles)
  "Mark a place between two siblings of the target where a space may have
to go, so that they don't run together as one token.  VIEW decides."
  (push (make-segment "" (cons (list :layout-new) styles) :gap) *segments*))

(defun emit-items (items styles change dotted mode trivia)
  "Show ITEMS, a list of (base-p target-p thunk), the children of a node
and what lands among them, in order, by MODE.  DOTTED is true for a
dotted list: its dot goes before the last item of the base and before
the last item of the target.  TRIVIA is a function of a part and a mode
that shows that part of the node's trivia."
  (let ((base-last (and dotted (not (eq mode :new))
                        (position-if #'first items :from-end t)))
        (target-last (and dotted (not (eq mode :old))
                          (position-if #'second items :from-end t)))
        (previous-target nil))
    (loop for (base-p target-p thunk) in items
          for index from 0
          do (when (and (eql index target-last) previous-target)
               ;; The dot, or the trivia before it, must not run on from
               ;; the last token before it.
               (gap-mark styles))
             (cond ((and base-last (eql base-last target-last) (= index base-last))
                    (funcall trivia :dot mode)
                    (put "." styles change))
                   (t
                    (when (eql index base-last)
                      (if (eq mode :kept)
                          (progn
                            (let ((dot (list :dot :delete))
                                  (pieces (getf (funcall trivia :old nil) :dot)))
                              (put-space (subseq pieces 0 (leading-count pieces)) styles :space-old)
                              (put (pieces-text (nthcdr (leading-count pieces) pieces))
                                   (cons (list :delete) styles) dot)
                              (put "." (cons (list :delete) styles) dot)))
                          (progn
                            (funcall trivia :dot mode)
                            (put "." styles change))))
                    (when (eql index target-last)
                      (if (eq mode :kept)
                          (progn
                            (let ((dot (list :dot :insert))
                                  (pieces (getf (funcall trivia :new nil) :dot)))
                              (put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
                              (put (pieces-text (nthcdr (leading-count pieces) pieces))
                                   (cons (list :insert) styles) dot)
                              (put "." (cons (list :insert) styles) dot)))
                          (progn
                            (funcall trivia :dot mode)
                            (put "." styles change))))))
             ;; In mode :OLD no item is in the target.
             (when (and target-p previous-target)
               (gap-mark styles))
             (funcall thunk)
             (when target-p
               (setf previous-target t)))
    ;; Nor may the trivia that closes the node.
    (when previous-target
      (gap-mark styles))))

(defun emit-shell (node items styles change mode trivia)
  "Show NODE around ITEMS, its children: its label or parentheses, and the
trivia TRIVIA gives for its :END and :DOT parts, by MODE."
  (let ((kind (node-kind node))
        (label (node-label node)))
    (unless (or (null label) (stringp label))
      (error 'structural-diff-type-error :datum label :expected-type '(or null string)))
    (case kind
      (:source
       (emit-items items styles change nil mode trivia)
       (funcall trivia :end mode))
      ((:list :dotted-list :vector)
       (put (or label "(") styles change)
       (emit-items items styles change (eq kind :dotted-list) mode trivia)
       (funcall trivia :end mode)
       (put ")" styles change))
      (t
       (when label
         (put label styles change))
       (emit-items items styles change nil mode trivia)
       (funcall trivia :end mode)))))

(defun emit-marked-occ (occ mode styles mark edit)
  "Show the node of the base at OCC by MODE, :OLD or :NEW, in STYLES and
inside the mark MARK, for EDIT.  The white space the node starts with is
shown before the mark, so that the mark hugs the node: as new layout in
mode :NEW, and in mode :OLD as old white space that is shown all the
same."
  (let* ((retrivia (gethash occ (state :retrivia)))
         (trivia (if (and retrivia (eq mode :new)) (edit-tree retrivia) (node-trivia (occ-node occ))))
         (pieces (getf trivia :before)))
    (put-space (subseq pieces 0 (leading-count pieces)) styles (if (eq mode :new) :layout-new :space-old))
    (emit-occ occ mode (cons mark styles) edit :leading)))

(defun emit-marked-tree (insert node styles mark edit)
  "Show NODE, the root of a tree that INSERT, or a replace when INSERT is
NIL, brings in, in STYLES and inside the mark MARK, for EDIT, with the
white space it starts with before the mark, as new layout."
  (let ((pieces (getf (node-trivia node) :before)))
    (put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
    (emit-tree insert node '() (cons mark styles) edit :leading)))

(defun emit-landed (edit styles)
  "Show what EDIT, an insert or a move, brings to where it lands."
  (if (eq (edit-kind edit) :insert)
      (emit-marked-tree edit (edit-tree edit) styles (list :insert) edit)
      (emit-marked-occ (occ-at (state :root) (edit-path edit)) :new styles
                       (cons :move-to (gethash edit (state :numbers))) edit)))

(defun landing-items (key styles)
  "The items of what lands in the gap KEY."
  (mapcar (lambda (edit)
            (list nil t (lambda () (emit-landed edit styles))))
          (gethash key (state :landings))))

(defun opaque-lines (text)
  "The lines of TEXT, each with its line end."
  (let ((lines '())
        (start 0)
        (index 0)
        (length (length text)))
    (loop while (< index length)
          do (let ((end (line-end-at text index)))
               (if (plusp end)
                   (progn
                     (push (subseq text start (+ index end)) lines)
                     (setf index (+ index end)
                           start index))
                   (incf index))))
    ;; The last line, empty when TEXT ends with a line end.
    (push (subseq text start) lines)
    (coerce (nreverse lines) 'vector)))

(defun emit-line-diff (old new styles change)
  "Show the text OLD replaced by the text NEW as a diff of their lines: the
lines of the longest common subsequence in both, and the others as
deleted or inserted, each with the white space it starts with before its
mark.  A deleted line with no line end, the last, that an inserted line
follows shares its place with it: the white space of the new line is
shown there, and that of the old is layout."
  (flet ((lead (line)
           (or (position-if-not (lambda (char) (member char '(#\Space #\Tab #\Page))) line)
               (length line)))
         (space (text style)
           (put text (cons (list style) styles) (list :space))))
  (let* ((xs (opaque-lines old))
         (ys (opaque-lines new))
         (n (length xs))
         (m (length ys))
         (table (make-array (list (1+ n) (1+ m)) :initial-element 0)))
    (loop for i from (1- n) downto 0
          do (loop for j from (1- m) downto 0
                   do (setf (aref table i j)
                            (if (string= (aref xs i) (aref ys j))
                                (1+ (aref table (1+ i) (1+ j)))
                                (max (aref table (1+ i) j) (aref table i (1+ j)))))))
    (let ((i 0) (j 0) (ops '()))
      (loop while (or (< i n) (< j m))
            do (cond ((and (< i n) (< j m) (string= (aref xs i) (aref ys j)))
                      (push (list :keep (aref xs i)) ops)
                      (incf i)
                      (incf j))
                     ((and (< i n) (or (= j m) (>= (aref table (1+ i) j) (aref table i (1+ j)))))
                      (push (list :delete (aref xs i)) ops)
                      (incf i))
                     (t
                      (push (list :insert (aref ys j)) ops)
                      (incf j))))
      (loop for tail on (nreverse ops)
            for (kind line) = (first tail)
            for next = (second tail)
            do (flet ((core (line mark)
                        (put (subseq line (lead line)) (cons (list mark) styles) change)))
                 (cond ((eq kind :keep)
                        (put line styles change))
                       ((and (eq kind :delete) (eq (first next) :insert) (plusp (length line))
                             (zerop (line-end-at line (1- (length line)))))
                        (space (subseq line 0 (lead line)) :layout-old)
                        (space (subseq (second next) 0 (lead (second next))) :layout-new)
                        (core line :delete)
                        (core (second next) :insert)
                        (pop (cdr tail)))
                       ((eq kind :delete)
                        (space (subseq line 0 (lead line)) :space-old)
                        (core line :delete))
                       (t
                        (space (subseq line 0 (lead line)) :layout-new)
                        (core line :insert)))))))))

(defun node-text (node)
  "The text of NODE, as WRITE-SOURCE writes it."
  (write-source node))

(defun emit-replace (occ edit styles)
  "Show the replace EDIT of the node at OCC, in a node that stays.  When
the old node and the new have the same trivia before them, it is shown
once, as text of both.  Otherwise the white space each starts with is
layout, outside the marks: the old is hidden and the new shown, as where
a change of layout alone is shown."
  (let* ((old (occ-node occ))
         (new (edit-tree edit))
         (before (getf (node-trivia old) :before))
         (shared (equal before (getf (node-trivia new) :before))))
    (when shared
      (put (pieces-text before) styles nil))
    (if (and (eq (node-kind old) :opaque) (eq (node-kind new) :opaque))
        (flet ((text (node space)
                 (let* ((pieces (getf (node-trivia node) :before))
                        (lead (if shared pieces (subseq pieces 0 (leading-count pieces)))))
                   (unless shared
                     (put-space lead styles space))
                   (subseq (node-text node) (length (pieces-text lead))))))
          (let ((old-text (text old :layout-old)))
            (emit-line-diff old-text (text new :layout-new) styles edit)))
        (if shared
            (progn
              (emit-occ occ :old (cons (list :delete) styles) edit t)
              (emit-tree nil new '() (cons (list :insert) styles) edit t))
            (let ((old-before (getf (node-trivia old) :before))
                  (new-before (getf (node-trivia new) :before)))
              ;; Both leads first, so that the marks of the old and the
              ;; new stand together.
              (put-space (subseq old-before 0 (leading-count old-before)) styles :layout-old)
              (put-space (subseq new-before 0 (leading-count new-before)) styles :layout-new)
              (emit-occ occ :old (cons (list :delete) styles) edit :leading)
              (emit-tree nil new '() (cons (list :insert) styles) edit :leading))))))

(defun child-items (occ mode styles change)
  "The items of the children of the base node at OCC, with what lands
among them, by MODE."
  (let ((children (occ-children occ))
        (removed (state :removed))
        (items '()))
    (dotimes (gap (1+ (length children)))
      (unless (eq mode :old)
        (dolist (item (landing-items (list :at occ gap) styles))
          (push item items)))
      (when (< gap (length children))
        (let* ((child (aref children gap))
               (edit (gethash child removed))
               (kind (and edit (edit-kind edit))))
          (push
           (ecase mode
             (:old
              (list t nil
                    (lambda ()
                      (case kind
                        ((nil) (emit-occ child :old styles change))
                        ((:delete :replace) (emit-marked-occ child :old styles (list :delete) edit))
                        (:move (emit-marked-occ child :old styles
                                                (cons :move-from (gethash edit (state :numbers)))
                                                edit))))))
             (:new
              (case kind
                ((nil) (list t t (lambda () (emit-occ child :new styles change))))
                (:replace (list t t (lambda ()
                                      (emit-marked-tree nil (edit-tree edit) styles (list :insert)
                                                        edit))))
                (t nil)))
             (:kept
              (case kind
                ((nil) (list t t (lambda () (emit-occ child :kept styles change))))
                (:replace (list t t (lambda () (emit-replace child edit styles))))
                (:delete (list t nil (lambda ()
                                       (emit-marked-occ child :old styles (list :delete) edit))))
                (:move (list t nil (lambda ()
                                     (emit-marked-occ child :old styles
                                                      (cons :move-from (gethash edit (state :numbers)))
                                                      edit)))))))
           items))))
    (remove nil (nreverse items))))

(defun emit-occ (occ mode styles change &optional skip-before)
  "Show the node of the base at OCC, with what is under it, by MODE: :OLD
as the base has it, :NEW as the target has it, and :KEPT with both.  With
SKIP-BEFORE true, the trivia before it is left out, and with SKIP-BEFORE
:LEADING the white space that trivia starts with."
  (let* ((node (occ-node occ))
         (edit (gethash occ (state :retrivia)))
         (old (node-trivia node))
         (new (if edit (edit-tree edit) old)))
    (flet ((trivia (part mode)
             (case part
               (:old old)
               (:new new)
               (t (put-trivia part old new edit mode styles change)))))
      (case skip-before
        ((nil) (trivia :before mode))
        (:leading (put-trivia :before old new edit mode styles change t)))
      (emit-shell node (child-items occ mode styles change) styles change mode #'trivia))))

(defun emit-tree (insert node path styles change &optional skip-before)
  "Show NODE, at PATH in the tree INSERT brings in, or a tree a replace
brings in when INSERT is NIL, with what lands in it.  With SKIP-BEFORE
true, the trivia before it is left out, and with SKIP-BEFORE :LEADING the
white space that trivia starts with."
  (let ((trivia (node-trivia node))
        (children (node-children node))
        (items '()))
    (case skip-before
      ((nil) (put (pieces-text (getf trivia :before)) styles change))
      (:leading (let ((pieces (getf trivia :before)))
                  (put (pieces-text (nthcdr (leading-count pieces) pieces)) styles change))))
    (dotimes (gap (1+ (length children)))
      (when insert
        (dolist (item (landing-items (list :in insert path gap) styles))
          (push item items)))
      (when (< gap (length children))
        (let ((child (aref children gap))
              (child-path (append path (list gap))))
          (push (list nil t (lambda () (emit-tree insert child child-path styles change)))
                items))))
    (emit-shell node (nreverse items) styles change :new
                (lambda (part mode)
                  (declare (ignore mode))
                  (case part
                    ((:old :new) trivia)
                    (t (put (pieces-text (getf trivia part)) styles change)))))))

(defun resolve-gaps (segments)
  "SEGMENTS, in order, with each mark of a gap replaced by a space of
layout where the target would otherwise run two tokens together, and
dropped elsewhere."
  ;; RECENT starts with a space, which no token goes on after, so it is
  ;; never empty.
  (let ((recent " ")
        (out '()))
    (flet ((inside-token-p ()
             ;; True if the target text so far ends inside a token: with a
             ;; character a token goes on after, or with one a backslash
             ;; escapes, as the last of #\( does.
             (let* ((end (length recent))
                    (slashes (loop for i from (- end 2) downto 0
                                   while (char= (char recent i) #\\)
                                   count t)))
               (or (oddp slashes) (token-end-p (char recent (1- end)))))))
      (loop for tail on segments
            for segment = (car tail)
            do (cond ((eq (segment-change segment) :gap)
                      (let ((next (loop for later in (rest tail)
                                        when (and (not (eq (segment-change later) :gap))
                                                  (in-target-p later))
                                          return (char (segment-text later) 0))))
                        (when (and next (inside-token-p) (token-end-p next))
                          (push (make-segment " " (segment-styles segment) (list :separator)) out)
                          (setf recent " "))))
                     (t
                      (push segment out)
                      (when (in-target-p segment)
                        (let ((text (concatenate 'string recent (segment-text segment))))
                          (setf recent (subseq text (max 0 (- (length text) 64))))))))))
    (nreverse out)))

(defun view (base script)
  "The view of SCRIPT on the source BASE: three values, the list of
segments in order, the tree of BASE, and the list of the edits."
  (let* ((base (source-tree base))
         (edits (edit-list script))
         (numbers (make-hash-table :test 'eq))
         (count 0))
    (dolist (edit edits)
      (when (eq (edit-kind edit) :move)
        (setf (gethash edit numbers) (incf count))))
    (multiple-value-bind (root removed landings retrivia) (prepare base edits)
      (let ((*state* (list :root root :removed removed :landings landings :retrivia retrivia
                           :numbers numbers :changes (make-hash-table :test 'equal)))
            (*segments* '()))
        (let ((replacement (gethash root removed)))
          (if replacement
              (progn
                (emit-occ root :old (list (list :delete)) replacement)
                (emit-tree nil (edit-tree replacement) '() (list (list :insert)) replacement))
              (emit-occ root :kept '() nil)))
        (values (resolve-gaps (nreverse *segments*)) base edits)))))

(defun side-text (segments test)
  "The text of the segments of SEGMENTS that pass TEST."
  (with-output-to-string (out)
    (dolist (segment segments)
      (when (funcall test segment)
        (write-string (segment-text segment) out)))))

;;; PATCH-SOURCE.

(defun patch-source (base script)
  "The text that SCRIPT, an edit script or a list of edits, makes of the
source BASE, a string or a tree READ-SOURCE made, which the script must
be against.  Only what the edits touch changes: the rest of BASE is kept
character for character, comments and white space included.  For the
script DIFF-SOURCE makes of two texts, it is the second text exactly.
For a part of a script, a space is put between two neighbours that
would otherwise run together as one token.  An error of type EDIT-ERROR
is signalled when the edits don't fit BASE, as by APPLY-EDITS."
  (side-text (view base script) #'in-target-p))

;;; Where each segment is.

(defun placed (segments)
  "For each of SEGMENTS, in order, a list (segment base-start target-start):
where it starts in the base and in the target, in code points, or NIL
on a side it is not part of."
  (let ((base 0)
        (target 0))
    (mapcar (lambda (segment)
              (let ((length (code-point-length (segment-text segment)))
                    (in-base (in-base-p segment))
                    (in-target (in-target-p segment)))
                (prog1 (list segment (and in-base base) (and in-target target))
                  (when in-base (incf base length))
                  (when in-target (incf target length)))))
            segments)))

(defun change-kind (change)
  "The kind of change CHANGE stands for, an edit or a list."
  (if (consp change)
      (ecase (first change)
        (:trivia (second change))
        (:dot (second change))
        ((:separator :space) :layout))
      (edit-kind change)))

;;; SOURCE-CHANGES.

(defun intervals (spans)
  "SPANS, a list of (start . end), merged where one ends where the next
starts, in order."
  (let ((merged '()))
    (dolist (span (sort (copy-list spans) #'< :key #'car))
      (if (and merged (= (cdr (first merged)) (car span)))
          (setf (cdr (first merged)) (cdr span))
          (push (cons (car span) (cdr span)) merged)))
    (nreverse merged)))

(defun source-changes (base script &key layout)
  "The changes SCRIPT, an edit script or a list of edits, makes to the
source BASE, a string or a tree READ-SOURCE made, as a list of property
lists, in the order they come in the text:

  (:kind kind :base range :target range :move number)

The kind is :DELETE, :INSERT, :REPLACE, :MOVE, :COMMENT (trivia whose
comments changed) or :LAYOUT (trivia that changed in white space only,
listed only when LAYOUT is true).  The ranges are source ranges, six
integers as SOURCE-RANGE-START and the other readers take apart: :BASE in
the text of BASE and :TARGET in the text PATCH-SOURCE gives, NIL on a side
the change has no text on.  A delete gives one entry for each stretch of
text it takes away, and an insert one for each it adds, so what moves out
of a deleted node, or into an inserted one, is not part of them.  NUMBER
numbers the moves from 1, in the order of the script, and is NIL for the
others."
  (let* ((segments (view base script))
         (base-text (side-text segments #'in-base-p))
         (target-text (side-text segments #'in-target-p))
         (base-range (ranger base-text))
         (target-range (ranger target-text))
         (spans (make-hash-table :test 'eq))
         (order '())
         (numbers (make-hash-table :test 'eq))
         (moves (make-hash-table))
         (count 0))
    (dolist (edit (edit-list script))
      (when (eq (edit-kind edit) :move)
        (setf (gethash edit numbers) (incf count)
              (gethash count moves) edit)))
    ;; A segment counts for its own change, and for every move it is
    ;; shown inside: a move's text holds the changes made inside it.
    (loop for (segment base-start target-start) in (placed segments)
          for length = (code-point-length (segment-text segment))
          do (dolist (change (remove-duplicates
                              (remove nil (cons (segment-change segment)
                                                (loop for (kind . number) in (segment-styles segment)
                                                      when (member kind '(:move-from :move-to))
                                                        collect (gethash number moves))))))
               (unless (gethash change spans)
                 (push change order)
                 (setf (gethash change spans) (list '() '())))
               (let ((entry (gethash change spans)))
                 (when base-start
                   (push (cons base-start (+ base-start length)) (first entry)))
                 (when target-start
                   (push (cons target-start (+ target-start length)) (second entry))))))
    (let ((changes '()))
      (dolist (change (nreverse order))
        (let* ((kind (change-kind change))
               (entry (gethash change spans))
               (bases (intervals (first entry)))
               (targets (intervals (second entry)))
               (number (gethash change numbers)))
          (flet ((add (base target)
                   (push (list :kind kind
                               :base (and base (funcall base-range (car base) (cdr base)))
                               :target (and target (funcall target-range (car target) (cdr target)))
                               :move number)
                         changes))
                 (whole (spans)
                   (and spans (cons (car (first spans)) (cdr (car (last spans)))))))
            (case kind
              (:layout (when layout (add (whole bases) (whole targets))))
              (:delete (dolist (span bases) (add span nil)))
              (:insert (dolist (span targets) (add nil span)))
              (t (add (whole bases) (whole targets)))))))
      (nreverse changes))))

;;; RENDER-SOURCE-DIFF.

(defun shown-styles (styles layout)
  "The styles of STYLES a rendering marks, outermost first, or :HIDDEN
when the text is not shown at all.  Changes of layout are left unmarked,
and the old layout hidden, unless LAYOUT is true; the white space a
deleted or moved node starts with is shown unmarked.  Layout inside a mark
of its own side is plain text of that mark."
  (let ((shown '()))
    (loop for (style . outer) on styles
          do (flet ((inside (test)
                      ;; Inside a mark of the same side, layout is plain
                      ;; text of that mark.
                      (some (lambda (style) (funcall test (car style))) outer)))
               (case (car style)
                 (:layout-old (cond ((inside #'base-only-p))
                                    (layout (push (cons :delete nil) shown))
                                    (t (return-from shown-styles :hidden))))
                 (:space-old (when (and layout (not (inside #'base-only-p)))
                               (push (cons :delete nil) shown)))
                 (:layout-new (when (and layout (not (inside #'target-only-p)))
                                (push (cons :insert nil) shown)))
                 (t (push style shown)))))
    shown))

(defun open-mark (style colour)
  "The text that starts a mark of STYLE, plain or in COLOUR."
  (destructuring-bind (kind . number) style
    (if colour
        (format nil "~C[~Am~@[<~D>~]" (code-char 27)
                (ecase kind ((:delete) 31) ((:insert) 32) ((:move-from :move-to) 36))
                number)
        (ecase kind
          (:delete "[-")
          (:insert "{+")
          (:move-from (format nil "[<~D " number))
          (:move-to (format nil "{>~D " number))))))

(defun close-mark (style colour)
  "The text that ends a mark of STYLE, plain; in COLOUR, the reset."
  (if colour
      (format nil "~C[0m" (code-char 27))
      (ecase (car style)
        (:delete "-]")
        (:insert "+}")
        (:move-from "<]")
        (:move-to ">}"))))

(defun piece-lines (pieces)
  "PIECES, a list of (text styles base-start target-start), split into
lines, each a list of pieces whose last text ends with the line end."
  (let ((lines '())
        (line '()))
    (dolist (piece pieces)
      (destructuring-bind (text styles base target) piece
        (let ((start 0)
              (index 0)
              (base-offset base)
              (target-offset target))
          (flet ((emit (end)
                   (when (< start end)
                     (let ((part (subseq text start end)))
                       (push (list part styles base-offset target-offset) line)
                       (let ((length (code-point-length part)))
                         (when base-offset (incf base-offset length))
                         (when target-offset (incf target-offset length))))
                     (setf start end))))
            (loop while (< index (length text))
                  do (let ((end (line-end-at text index)))
                       (if (plusp end)
                           (progn
                             (emit (+ index end))
                             (push (nreverse line) lines)
                             (setf line '()
                                   index (+ index end)))
                           (incf index))))
            (emit (length text))))))
    (when line
      (push (nreverse line) lines))
    (nreverse lines)))

(defun changed-line-p (line)
  (some #'second line))

(defun hunks (count changed context)
  "The hunks of COUNT lines, of which the predicate CHANGED says which
changed: a list of (start . end), the lines from START below END, with
CONTEXT lines around each change, or all lines in one when CONTEXT is
NIL.  Hunks that touch or overlap are joined."
  (if (null context)
      (and (plusp count) (list (cons 0 count)))
      (let ((hunks '()))
        (dotimes (i count)
          (when (funcall changed i)
            (let ((start (max 0 (- i context)))
                  (end (min count (+ i context 1))))
              (if (and hunks (<= start (cdr (first hunks))))
                  (setf (cdr (first hunks)) (max end (cdr (first hunks))))
                  (push (cons start end) hunks)))))
        (nreverse hunks))))

(defun header (stream colour base-line base-count target-line target-count)
  (format stream "~:[~;~:*~A~]@@ -~D,~D +~D,~D @@~:[~;~:*~A~]~%"
          (and colour (format nil "~C[36m" (code-char 27)))
          base-line base-count target-line target-count
          (and colour (format nil "~C[0m" (code-char 27)))))

(defun line-of (starts offset)
  "The line, from 1, of the code point OFFSET, by the line starts STARTS."
  (let ((low 0)
        (high (1- (length starts))))
    (loop while (< low high)
          do (let ((middle (ceiling (+ low high) 2)))
               (if (<= (aref starts middle) offset)
                   (setf low middle)
                   (setf high (1- middle)))))
    (1+ low)))

(defun span-lines (starts start end)
  "The first line and the number of lines of the text from the code point
START below END, which is after it, by the line starts STARTS."
  (let ((first (line-of starts start)))
    (values first (1+ (- (line-of starts (1- end)) first)))))

(defun write-marked (pieces stream colour)
  "Write PIECES, a list of (text styles ...), with their marks: brackets,
or with COLOUR the ANSI colour of each piece's innermost style, the
number of a move where it starts, and no colour on line ends."
  (let ((open '())
        (current nil))
    (flet ((colour-to (wanted)
             ;; Switch the colour written to WANTED, a style or NIL.
             (let ((code (and wanted (open-mark (cons (car wanted) nil) t))))
               (unless (equal code current)
                 (when current
                   (write-string (close-mark nil t) stream))
                 (when code
                   (write-string code stream))
                 (setf current code)))))
    (dolist (piece pieces)
      (destructuring-bind (text styles &rest ignored) piece
        (declare (ignore ignored))
        ;; OPEN and STYLES are both innermost first; the outer part they
        ;; share stays open.
        (let ((shared (loop for a in (reverse open)
                            for b in (reverse styles)
                            while (equal a b)
                            count t)))
          (loop while (> (length open) shared)
                do (let ((style (pop open)))
                     (unless colour
                       (write-string (close-mark style nil) stream))))
          (dolist (style (nthcdr shared (reverse styles)))
            (push style open)
            (cond ((not colour)
                   (write-string (open-mark style nil) stream))
                  ((cdr style)
                   (colour-to style)
                   (format stream "<~D>" (cdr style))))))
        (if colour
            (let ((start 0))
              (dotimes (i (length text))
                (when (member (char text i) '(#\Linefeed #\Return))
                  (when (< start i)
                    (colour-to (first styles))
                    (write-string text stream :start start :end i))
                  (colour-to nil)
                  (write-char (char text i) stream)
                  (setf start (1+ i))))
              (when (< start (length text))
                (colour-to (first styles))
                (write-string text stream :start start)))
            (write-string text stream))))
    (if colour
        (colour-to nil)
        (loop while open
              do (write-string (close-mark (pop open) nil) stream))))))

(defun render-inline (pieces stream colour context base-starts target-starts)
  "Write the inline view of PIECES."
  (let* ((lines (coerce (piece-lines pieces) 'vector))
         (hunks (hunks (length lines) (lambda (i) (changed-line-p (aref lines i))) context)))
    (dolist (hunk hunks)
      (let* ((in-hunk (loop for i from (car hunk) below (cdr hunk) append (aref lines i))))
        (when context
          (flet ((side (key starts)
                   ;; A side shows no text in a hunk only when it shows
                   ;; none before it either: what a hunk changes starts on
                   ;; a line with text of both, or at the start.  So, as in
                   ;; diff -u, such a side is at line 0 with no lines.
                   (let ((offsets (remove nil (mapcar key in-hunk)))
                         (ends (loop for piece in in-hunk
                                     when (funcall key piece)
                                       collect (+ (funcall key piece)
                                                  (code-point-length (first piece))))))
                     (if offsets
                         (span-lines starts (reduce #'min offsets) (reduce #'max ends))
                         (values 0 0)))))
            (multiple-value-bind (base-line base-count) (side #'third base-starts)
              (multiple-value-bind (target-line target-count) (side #'fourth target-starts)
                (header stream colour base-line base-count target-line target-count)))))
        (write-marked in-hunk stream colour)
        (let ((last (first (car (last in-hunk)))))
          (when (and context (zerop (line-end-at last (1- (length last)))))
            (terpri stream)))))))

(defun cells (pieces colour)
  "The cells of one line of one side, PIECES, for a column: a list of
(string . style-or-nil) of one character each, with the marks as cells
of their own when plain, tabs as spaces to the next multiple of 8, and
the line end left out."
  (let ((cells '())
        (open '())
        (column 0))
    (flet ((add (char style)
             (push (cons (string char) style) cells)
             (incf column)))
      (dolist (piece pieces)
        (destructuring-bind (text styles &rest ignored) piece
          (declare (ignore ignored))
          (when (every (lambda (char) (member char '(#\Linefeed #\Return))) text)
            (setf styles open))
          (unless colour
            (let ((shared (loop for a in (reverse open)
                                for b in (reverse styles)
                                while (equal a b)
                                count t)))
              (loop while (> (length open) shared)
                    do (loop for char across (close-mark (pop open) nil) do (add char nil)))
              (dolist (style (nthcdr shared (reverse styles)))
                (loop for char across (open-mark style nil) do (add char nil))
                (push style open))))
          (when colour
            ;; A move's number shows where its text starts.
            (dolist (style styles)
              (when (and (cdr style) (not (member style open :test #'equal)))
                (loop for char across (format nil "<~D>" (cdr style))
                      do (add char style))))
            (setf open styles))
          (loop for char across text
                do (cond ((member char '(#\Linefeed #\Return)))
                         ((char= char #\Tab)
                          (loop do (add #\Space (first styles))
                                until (zerop (mod column 8))))
                         (t (add char (first styles)))))))
      (unless colour
        (loop while open
              do (loop for char across (close-mark (pop open) nil) do (add char nil)))))
    (nreverse cells)))

(defun write-cells (cells width stream colour)
  "Write CELLS, padded with spaces to WIDTH."
  (let ((current nil))
    (dolist (cell cells)
      (when (and colour (not (equal (cdr cell) current)))
        (when current
          (write-string (close-mark nil t) stream))
        (setf current (cdr cell))
        (when current
          (write-string (open-mark (cons (car current) nil) t) stream)))
      (write-string (car cell) stream))
    (when (and colour current)
      (write-string (close-mark nil t) stream))
    (loop repeat (- width (length cells)) do (write-char #\Space stream))))

(defun chunks (cells width)
  "CELLS cut into rows of WIDTH, at least one row."
  (if (null cells)
      (list '())
      (loop while cells
            collect (loop repeat width while cells collect (pop cells)))))

(defun side-styles (styles side layout)
  "The styles of STYLES the SIDE, :BASE or :TARGET, of the side-by-side
view marks: the layout of that side is left unmarked unless LAYOUT is
true."
  (let ((own (if (eq side :base) '(:layout-old :space-old) '(:layout-new))))
    (loop for style in styles
          unless (and (member (car style) own) (not layout))
            collect (if (member (car style) own)
                        (list (if (eq side :base) :delete :insert))
                        style))))

(defun logical-lines (placed layout base-starts target-starts)
  "PLACED, segments with where they start, as the rows of the side-by-side
view: a vector of property lists, one for each line the two sides share
and one for each run of lines that differ, with :BASE and :TARGET the
lines of each side, as lists of pieces, :CHANGED true when a mark shows,
and :BASE-LINE and :TARGET-LINE where it starts."
  (let ((merged '())
        (line '()))
    ;; Lines of the view, cut only at line ends in text of both sides.
    (loop for (segment base target) in placed
          for text = (segment-text segment)
          do (if (segment-styles segment)
                 (push (list text (segment-styles segment) base target) line)
                 (let ((start 0)
                       (index 0))
                   (loop while (< index (length text))
                         do (let ((end (line-end-at text index)))
                              (if (plusp end)
                                  (let ((part (subseq text start (+ index end))))
                                    (push (list part nil base target) line)
                                    (incf base (code-point-length part))
                                    (incf target (code-point-length part))
                                    (push (nreverse line) merged)
                                    (setf line '()
                                          index (+ index end)
                                          start index))
                                  (incf index))))
                   (when (< start (length text))
                     (push (list (subseq text start) nil base target) line)))))
    (when line
      (push (nreverse line) merged))
    (setf merged (nreverse merged))
    (let ((rows '()))
      (loop while merged
            do (let ((run (if (some #'second (first merged))
                              (loop while (and merged (some #'second (first merged)))
                                    append (pop merged))
                              (pop merged))))
                 (flet ((side (side in)
                          (piece-lines
                           (loop for (text styles base target) in run
                                 when (funcall in styles)
                                   collect (list text (side-styles styles side layout)
                                                 base target))))
                        (start (key)
                          (loop for piece in run
                                thereis (funcall key piece))))
                   (let ((lefts (side :base (lambda (styles)
                                              (notany (lambda (s) (target-only-p (car s))) styles))))
                         (rights (side :target (lambda (styles)
                                                 (notany (lambda (s) (base-only-p (car s))) styles)))))
                     (push (list :base lefts :target rights
                                 :changed (or (some #'changed-line-p lefts)
                                              (some #'changed-line-p rights))
                                 :base-line (line-of base-starts (or (start #'third) 0))
                                 :target-line (line-of target-starts (or (start #'fourth) 0)))
                           rows)))))
      (coerce (nreverse rows) 'vector))))

(defun render-side-by-side (placed stream colour context width layout base-starts target-starts)
  "Write the side-by-side view of PLACED, segments with where they start."
  (let* ((column (max 1 (floor (- width 3) 2)))
         (logical (logical-lines placed layout base-starts target-starts))
         (hunks (hunks (length logical)
                       (lambda (i) (getf (aref logical i) :changed))
                       context)))
    (dolist (hunk hunks)
      (when context
        (let ((first (aref logical (car hunk))))
          (format stream "~:[~;~:*~A~]@@ -~D +~D @@~:[~;~:*~A~]~%"
                  (and colour (format nil "~C[36m" (code-char 27)))
                  (getf first :base-line) (getf first :target-line)
                  (and colour (format nil "~C[0m" (code-char 27))))))
      (loop for i from (car hunk) below (cdr hunk)
            for block = (aref logical i)
            do (let ((lefts (getf block :base))
                     (rights (getf block :target)))
                 (loop for k from 0 below (max (length lefts) (length rights))
                       do (let ((left (chunks (cells (nth k lefts) colour) column))
                                (right (chunks (cells (nth k rights) colour) column)))
                            (loop for r from 0 below (max (length left) (length right))
                                  do (write-cells (nth r left) column stream colour)
                                     (write-string " | " stream)
                                     (write-cells (nth r right) column stream colour)
                                     (terpri stream)))))))))

(defun render-source-diff (base script &key (style :inline) colour (context 3) layout
                                            (width 160) stream)
  "Show SCRIPT, an edit script or a list of edits, on the source BASE, a
string or a tree READ-SOURCE made, as text: to STREAM when it is given,
returning NIL, and as a new string, which is returned, when it is not.

STYLE :INLINE shows the base text with each change marked where it is:
[-x-] for text deleted, {+x+} for text inserted, [<1 x<] where move 1
takes x from and {>1 x>} where it lands, with the moves numbered from 1
in the order of the script.  A replace is a deletion and an insertion,
and a changed comment the same.  STYLE :SIDE-BY-SIDE shows the base on
the left and the target on the right, in columns that together take
WIDTH characters, lined up where the two have the same lines.  With
COLOUR true, ANSI colours stand for the marks: red for deleted, green for
inserted and cyan for moved, with the move's number as <1>.  With
CONTEXT a number, only the lines that changed are shown, with CONTEXT
lines around them, in hunks headed @@ -line,count +line,count @@ in the
base and the target; with CONTEXT NIL the whole text is shown.  Changes
of white space alone show only when LAYOUT is true; otherwise the target's
layout is shown unmarked.  An error of type EDIT-ERROR is signalled when
the edits don't fit BASE, and one of type STRUCTURAL-DIFF-TYPE-ERROR when
an argument is of the wrong type."
  (unless (member style '(:inline :side-by-side))
    (error 'structural-diff-type-error :datum style :expected-type '(member :inline :side-by-side)))
  (unless (typep context '(or null (integer 0)))
    (error 'structural-diff-type-error :datum context :expected-type '(or null (integer 0))))
  (unless (typep width '(integer 5))
    (error 'structural-diff-type-error :datum width :expected-type '(integer 5)))
  (let* ((segments (view base script))
         (placed (placed segments))
         (base-text (side-text segments #'in-base-p))
         (target-text (side-text segments #'in-target-p))
         (base-starts (line-starts base-text (code-point-offsets base-text)))
         (target-starts (line-starts target-text (code-point-offsets target-text))))
    (flet ((render (out)
             (if (eq style :inline)
                 (render-inline (loop for (segment base target) in placed
                                      for shown = (shown-styles (segment-styles segment) layout)
                                      unless (eq shown :hidden)
                                        collect (list (segment-text segment) (reverse shown)
                                                      base target))
                                out colour context base-starts target-starts)
                 (render-side-by-side placed out colour context width layout
                                      base-starts target-starts))))
      (if stream
          (progn (render stream) nil)
          (with-output-to-string (out)
            (render out))))))

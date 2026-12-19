;;;; src/source-diff.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The source diff: diffing Common Lisp source, and patching it.
;;;;
;;;;   TOP-LEVEL-KEY     the key of a top-level form, such as DEFUN FOO
;;;;   DIFF-SOURCE       DIFF on two texts, with the keys and :TRIVIA edits
;;;;   PATCH-SOURCE      the text a script makes of a base text
;;;;
;;;; The patch, and the description of a diff of source that every output
;;;; target is made from (src/description.lisp), work from one view of a
;;;; script on its base: a list of segments of text, each with the styles
;;;; it is shown in and the change it belongs to.  A style is a list (kind
;;;; number change): its kind, the number of a move, and the change it
;;;; marks.  The kinds :DELETE, :MOVE-FROM, :UNWRAP, :LAYOUT-OLD and
;;;; :SPACE-OLD are text of the base only, and :INSERT, :MOVE-TO, :WRAP and
;;;; :LAYOUT-NEW text of the target only; a segment with no style is in
;;;; both.  Styles nest, innermost first, so a delete inside a move that
;;;; lands is in neither.  The base text is the segments with no style of
;;;; the target only, and the patched text the segments with no style of
;;;; the base only.  So the output targets and the patch can't disagree.
;;;;
;;;; A node that a script keeps in place is shown with both sides of the
;;;; changes inside it.  A node that is deleted, replaced, or moved away is
;;;; shown as the base has it, with the changes the base side sees inside
;;;; it; a node that lands somewhere is shown as the target has it.  A
;;;; wrap or an unwrap is shown as such where its nodes can stay in their
;;;; place: see "Wraps and unwraps" below.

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

(defun make-style (kind change &optional number)
  "A style of KIND for CHANGE, an edit or a list, with the NUMBER of a
move."
  (list kind number change))

(defun style-kind (style) (first style))
(defun style-number (style) (second style))
(defun style-change (style) (third style))

(defun base-only-p (kind)
  (member kind '(:delete :move-from :unwrap :layout-old :space-old)))

(defun target-only-p (kind)
  (member kind '(:insert :move-to :wrap :layout-new)))

(defun in-base-p (segment)
  "True if SEGMENT is text of the base."
  (notany (lambda (style) (target-only-p (style-kind style))) (segment-styles segment)))

(defun in-target-p (segment)
  "True if SEGMENT is text of the target."
  (notany (lambda (style) (base-only-p (style-kind style))) (segment-styles segment)))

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
  "The tables of the script being viewed: a property list of :ROOT,
:REMOVED, :LANDINGS, :RETRIVIA, :NUMBERS, :SHOWN and :CHANGES.")

(defun state (key)
  (getf *state* key))

(defun trivia-change (edit part layout)
  "The change for the PART of the trivia that EDIT, a :TRIVIA edit, gives:
the same object each time, a list (:trivia kind edit), whose kind is
:LAYOUT when LAYOUT is true and :COMMENT otherwise."
  (let ((table (state :changes)))
    (or (gethash (cons edit part) table)
        (setf (gethash (cons edit part) table)
              (list :trivia (if layout :layout :comment) edit)))))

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
  (let ((change (list :space)))
    (put (pieces-text pieces) (cons (make-style style change) styles) change)))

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
               (put (pieces-text old-pieces) (cons (make-style :layout-old change) styles) change))
             (unless (eq mode :old)
               (put (pieces-text new-pieces) (cons (make-style :layout-new change) styles) change))))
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
                     (put (pieces-text old-core) (cons (make-style :delete change) styles) change))
                   (unless (eq mode :old)
                     (put (pieces-text new-core) (cons (make-style :insert change) styles) change))
                   (unless (eq mode :new)
                     (put-space old-trail styles :layout-old))
                   (unless (eq mode :old)
                     (put-space new-trail styles :layout-new))
                   (put (pieces-text (last old-rest tail)) styles nil)))))))))

(defun gap-mark (styles)
  "Mark a place between two siblings of the target where a space may have
to go, so that they don't run together as one token.  VIEW decides."
  (push (make-segment "" (cons (make-style :layout-new nil) styles) :gap) *segments*))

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
                                   (cons (make-style :delete dot) styles) dot)
                              (put "." (cons (make-style :delete dot) styles) dot)))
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
                                   (cons (make-style :insert dot) styles) dot)
                              (put "." (cons (make-style :insert dot) styles) dot)))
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

(defun emit-marked-occ (occ mode styles kind edit)
  "Show the node of the base at OCC by MODE, :OLD or :NEW, in STYLES and
inside a mark of KIND, for EDIT.  The white space the node starts with is
shown before the mark, so that the mark hugs the node: as new layout in
mode :NEW, and in mode :OLD as old white space that is shown all the
same."
  (let* ((retrivia (gethash occ (state :retrivia)))
         (trivia (if (and retrivia (eq mode :new)) (edit-tree retrivia) (node-trivia (occ-node occ))))
         (pieces (getf trivia :before)))
    (put-space (subseq pieces 0 (leading-count pieces)) styles (if (eq mode :new) :layout-new :space-old))
    (emit-occ occ mode (cons (make-style kind edit (gethash edit (state :numbers))) styles)
              edit :leading)))

(defun emit-marked-tree (insert node styles kind edit)
  "Show NODE, the root of a tree that INSERT, or a replace when INSERT is
NIL, brings in, in STYLES and inside a mark of KIND, for EDIT, with the
white space it starts with before the mark, as new layout."
  (let ((pieces (getf (node-trivia node) :before)))
    (put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
    (emit-tree insert node '() (cons (make-style kind edit) styles) edit :leading)))

(defun emit-landed (edit styles)
  "Show what EDIT, an insert or a move, brings to where it lands."
  (if (eq (edit-kind edit) :insert)
      (emit-marked-tree edit (edit-tree edit) styles :insert edit)
      (emit-marked-occ (occ-at (state :root) (edit-path edit)) :new styles :move-to edit)))

(defun landing-items (key styles)
  "The items of what lands in the gap KEY, but for the parts of a wrap or
an unwrap shown as such, which are shown where their nodes are."
  (loop for edit in (gethash key (state :landings))
        unless (gethash edit (state :shown))
          collect (let ((edit edit))
                    (list nil t (lambda () (emit-landed edit styles))))))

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
           (let ((space (list :space)))
             (put text (cons (make-style style space) styles) space))))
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
                        (put (subseq line (lead line)) (cons (make-style mark change) styles) change)))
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
         (shared (equal before (getf (node-trivia new) :before)))
         (delete (cons (make-style :delete edit) styles))
         (insert (cons (make-style :insert edit) styles)))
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
              (emit-occ occ :old delete edit t)
              (emit-tree nil new '() insert edit t))
            (let ((old-before (getf (node-trivia old) :before))
                  (new-before (getf (node-trivia new) :before)))
              ;; Both leads first, so that the marks of the old and the
              ;; new stand together.
              (put-space (subseq old-before 0 (leading-count old-before)) styles :layout-old)
              (put-space (subseq new-before 0 (leading-count new-before)) styles :layout-new)
              (emit-occ occ :old delete edit :leading)
              (emit-tree nil new '() insert edit :leading))))))

;;; Wraps and unwraps.
;;;
;;; A wrap or an unwrap is shown as such when its nodes can be shown where
;;; they are without changing the order of the target: nothing but the
;;; wrap itself lands in the gaps from where it lands to its nodes, and
;;; nothing but its moves lands in the new node; for an unwrap, nothing
;;; but its moves lands in the gaps from the old node to where they land.
;;; Then the new node's own text is marked as a wrap around its nodes, or
;;; the old node's own text as an unwrap around them, and the nodes are
;;; not marked as moved.  Otherwise its edits are shown as they are, an
;;; insert or a delete and numbered moves.

(defun gaps-clear-p (landings parent from to allowed)
  "True if what lands in the gaps of the occurrence PARENT from FROM to
TO, by the table LANDINGS, is all in the list ALLOWED."
  (loop for gap from (min from to) to (max from to)
        always (subsetp (gethash (list :at parent gap) landings) allowed)))

(defun gone-between-p (removed parent gap first last)
  "True if every child of the occurrence PARENT between the gap GAP and the
children from index FIRST to LAST is gone from the target, deleted or
moved away, by the table REMOVED: a replaced child stays in its place."
  (loop for index from (if (<= gap first) gap (1+ last)) below (if (<= gap first) first gap)
        always (member (let ((edit (gethash (aref (occ-children parent) index) removed)))
                         (and edit (edit-kind edit)))
                       '(:delete :move))))

(defun wrap-shown (root edit edits landings removed)
  "The edits of the wrap EDIT, an insert of shape :WRAP, when it can be
shown as such: the insert and its moves; or NIL."
  (let* ((place (edit-place edit))
         (moves (gethash (list :in edit '() 0) landings)))
    (when (and (eq (edit-shape edit) :wrap)
               (eq (first place) :at)
               (zerop (length (node-children (edit-tree edit))))
               (not (eq (node-kind (edit-tree edit)) :dotted-list))
               moves
               (every (lambda (move) (and (eq (edit-kind move) :move) (member move edits)))
                      moves))
      (let* ((parent (occ-at root (second place)))
             (gap (third place))
             (sources (mapcar (lambda (move) (occ-at root (edit-path move))) moves))
             (first-index (occ-index (first sources))))
        (when (and (loop for source in sources
                         for index from first-index
                         always (and (eq (occ-parent source) parent)
                                     (= (occ-index source) index)))
                   (gaps-clear-p landings parent gap first-index (list edit))
                   (gone-between-p removed parent gap first-index
                                   (+ first-index (length sources) -1))
                   (gaps-clear-p landings parent first-index (+ first-index (length sources))
                                 (list edit)))
          (cons edit moves))))))

(defun unwrap-shown (root edit landings removed)
  "The edits of the unwrap EDIT, a delete of shape :UNWRAP, when it can be
shown as such: the delete and its moves; or NIL."
  (let* ((occ (occ-at root (edit-path edit)))
         (children (coerce (occ-children occ) 'list))
         (moves (mapcar (lambda (child) (gethash child removed)) children))
         (place (and (first moves) (edit-place (first moves)))))
    (when (and (eq (edit-shape edit) :unwrap)
               children
               (not (eq (node-kind (occ-node occ)) :dotted-list))
               (every (lambda (move)
                        (and move (eq (edit-kind move) :move) (equal (edit-place move) place)))
                      moves)
               (eq (first place) :at)
               (eq (occ-at root (second place)) (occ-parent occ))
               (equal (gethash (list :at (occ-parent occ) (third place)) landings) moves)
               (gaps-clear-p landings (occ-parent occ) (third place) (occ-index occ) moves)
               (gaps-clear-p landings (occ-parent occ) (third place) (1+ (occ-index occ)) moves)
               (gone-between-p removed (occ-parent occ) (third place) (occ-index occ) (occ-index occ))
               (loop for gap from 0 to (length children)
                     never (gethash (list :at occ gap) landings)))
      (cons edit moves))))

(defun shown-shapes (root edits landings removed)
  "A table of the edits of EDITS that are part of a wrap or an unwrap shown
as such, each with the insert or the delete of its shape."
  (let ((shown (make-hash-table :test 'eq)))
    (dolist (edit edits)
      (let ((parts (case (edit-kind edit)
                     (:insert (and (eq (edit-shape edit) :wrap)
                                   (wrap-shown root edit edits landings removed)))
                     (:delete (and (eq (edit-shape edit) :unwrap)
                                   (unwrap-shown root edit landings removed))))))
        (dolist (part parts)
          (setf (gethash part shown) edit))))
    shown))

(defun emit-wrap (insert sources mode styles change)
  "Show the wrap INSERT, shown as such, around the nodes of the base at
SOURCES, by MODE, :NEW or :KEPT: the new node's own text marked as a
wrap, and the nodes shown in their place."
  (let* ((node (edit-tree insert))
         (trivia (node-trivia node))
         (pieces (getf trivia :before))
         (wrap (cons (make-style :wrap insert) styles)))
    (put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
    (put (pieces-text (nthcdr (leading-count pieces) pieces)) wrap insert)
    (emit-shell node
                (mapcar (lambda (source)
                          (list t t (lambda () (emit-occ source mode styles change))))
                        sources)
                wrap insert :new
                (lambda (part mode)
                  (declare (ignore mode))
                  (case part
                    ((:old :new) trivia)
                    (t (let ((pieces (getf trivia part)))
                         ;; The white space that starts it is outside the
                         ;; mark, so that the mark hugs what it marks.
                         (put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
                         (put (pieces-text (nthcdr (leading-count pieces) pieces)) wrap insert))))))))

(defun emit-unwrap (occ edit mode styles change)
  "Show the unwrap EDIT, shown as such, of the node of the base at OCC, by
MODE: :OLD or :KEPT, the old node's own text marked as an unwrap around
its children in their place, and :NEW the children alone."
  (let ((children (coerce (occ-children occ) 'list)))
    (if (eq mode :new)
        (emit-items (mapcar (lambda (child)
                              (list t t (lambda () (emit-occ child :new styles change))))
                            children)
                    styles change nil :new (lambda (part mode) (declare (ignore part mode))))
        (let* ((node (occ-node occ))
               (trivia (node-trivia node))
               (pieces (getf trivia :before))
               (unwrap (cons (make-style :unwrap edit) styles))
               (first t))
          (put-space (subseq pieces 0 (leading-count pieces)) styles :space-old)
          (put (pieces-text (nthcdr (leading-count pieces) pieces)) unwrap edit)
          (emit-shell node
                      (mapcar (lambda (child)
                                (list t nil
                                      (lambda ()
                                        ;; The children are in the target too:
                                        ;; they must not run together there.
                                        (when (and (eq mode :kept) (not first))
                                          (gap-mark styles))
                                        (setf first nil)
                                        (emit-occ child mode styles change))))
                              children)
                      unwrap edit :old
                      (lambda (part mode)
                        (declare (ignore mode))
                        (case part
                          ((:old :new) trivia)
                          (t (let ((pieces (getf trivia part)))
                               (put-space (subseq pieces 0 (leading-count pieces)) styles :space-old)
                               (put (pieces-text (nthcdr (leading-count pieces) pieces))
                                    unwrap edit))))))))))

(defun child-items (occ mode styles change)
  "The items of the children of the base node at OCC, with what lands
among them, by MODE."
  (let ((children (occ-children occ))
        (removed (state :removed))
        (shown (state :shown))
        (items '()))
    (dotimes (gap (1+ (length children)))
      (unless (eq mode :old)
        (dolist (item (landing-items (list :at occ gap) styles))
          (push item items)))
      (when (< gap (length children))
        (let* ((child (aref children gap))
               (edit (gethash child removed))
               (kind (and edit (edit-kind edit)))
               (shape (and edit (gethash edit shown))))
          (push
           (cond
             ;; A node a wrap shown as such takes in: in the base, it is
             ;; shown as it is; in the target, the first of them shows the
             ;; wrap around them all.
             ((and shape (eq kind :move) (eq (edit-kind shape) :insert))
              (let ((sources (loop for move in (gethash (list :in shape '() 0) (state :landings))
                                   collect (occ-at (state :root) (edit-path move)))))
                (cond ((eq mode :old)
                       (list t nil (lambda () (emit-occ child :old styles change))))
                      ((eq child (first sources))
                       (list t t (lambda () (emit-wrap shape sources mode styles change)))))))
             ;; A child of an unwrap shown as such is shown with it.
             ((and shape (eq kind :move))
              nil)
             ((and shape (eq kind :delete))
              (list t t (lambda () (emit-unwrap child edit mode styles change))))
             (t
              (ecase mode
                (:old
                 (list t nil
                       (lambda ()
                         (case kind
                           ((nil) (emit-occ child :old styles change))
                           ((:delete :replace) (emit-marked-occ child :old styles :delete edit))
                           (:move (emit-marked-occ child :old styles :move-from edit))))))
                (:new
                 (case kind
                   ((nil) (list t t (lambda () (emit-occ child :new styles change))))
                   (:replace (list t t (lambda ()
                                         (emit-marked-tree nil (edit-tree edit) styles :insert edit))))
                   (t nil)))
                (:kept
                 (case kind
                   ((nil) (list t t (lambda () (emit-occ child :kept styles change))))
                   (:replace (list t t (lambda () (emit-replace child edit styles))))
                   (:delete (list t nil (lambda () (emit-marked-occ child :old styles :delete edit))))
                   (:move (list t nil (lambda ()
                                        (emit-marked-occ child :old styles :move-from edit)))))))))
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
                          (let ((separator (list :separator)))
                            (push (make-segment " "
                                                (cons (make-style :layout-new separator)
                                                      (rest (segment-styles segment)))
                                                separator)
                                  out))
                          (setf recent " "))))
                     (t
                      (push segment out)
                      (when (in-target-p segment)
                        (let ((text (concatenate 'string recent (segment-text segment))))
                          (setf recent (subseq text (max 0 (- (length text) 64))))))))))
    (nreverse out)))

(defun view (base script)
  "The view of SCRIPT on the source BASE: five values, the list of
segments in order, the tree of BASE, the list of the edits, the table of
the edits of wraps and unwraps shown as such, and the table of the
numbers of the moves shown as moves, numbered from 1 in the order of the
script."
  (let* ((base (source-tree base))
         (edits (edit-list script))
         (numbers (make-hash-table :test 'eq))
         (count 0))
    (multiple-value-bind (root removed landings retrivia) (prepare base edits)
      (let ((shown (shown-shapes root edits landings removed)))
        (dolist (edit edits)
          (when (and (eq (edit-kind edit) :move) (not (gethash edit shown)))
            (setf (gethash edit numbers) (incf count))))
        (let ((*state* (list :root root :removed removed :landings landings :retrivia retrivia
                             :numbers numbers :shown shown
                             :changes (make-hash-table :test 'equal)))
              (*segments* '()))
          (let ((replacement (gethash root removed)))
            (if replacement
                (progn
                  (emit-occ root :old (list (make-style :delete replacement)) replacement)
                  (emit-tree nil (edit-tree replacement) '() (list (make-style :insert replacement))
                             replacement))
                (emit-occ root :kept '() nil)))
          (values (resolve-gaps (nreverse *segments*)) base edits shown numbers))))))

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

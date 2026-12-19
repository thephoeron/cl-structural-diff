;;;; src/text.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Two output targets made from the description of a diff of source
;;;; (src/description.lisp):
;;;;
;;;;   RENDER-SOURCE-DIFF  the text view, inline or side by side, plain or
;;;;                       in ANSI colour, under a line that names the
;;;;                       definition and the level
;;;;   SOURCE-CHANGES      the changed ranges as data, each with its kind,
;;;;                       level, group and record
;;;;
;;;; In the text view a mark is a pair (kind . number): the kind of a mark
;;;; of a part, and the number of a move for a move.

(in-package #:cl-structural-diff/rendering)

;;; SOURCE-CHANGES.

(defun source-description (base script)
  "The description of SCRIPT on the source BASE, after checking that BASE
is source."
  (unless (source-p base)
    (error 'structural-diff-type-error :datum base :expected-type '(or string node)))
  (describe-diff base script))

(defun source-changes (base script &key layout)
  "The changes SCRIPT, an edit script or a list of edits, makes to the
source BASE, a string or a tree READ-SOURCE made, as a list of property
lists, in the order they come in the text:

  (:kind kind :base range :target range :group group :level level :record record)

The kind is :DELETE, :INSERT, :REPLACE, :MOVE, :WRAP, :UNWRAP, :COMMENT
(trivia whose comments changed) or :LAYOUT (white space that changed,
listed only when LAYOUT is true).  The ranges are source ranges, six
integers as SOURCE-RANGE-START and the other readers take apart: :BASE in
the text of BASE and :TARGET in the text PATCH-SOURCE gives, NIL on a side
the change has no text on.  A delete gives one entry for each stretch of
text it takes away, and an insert one for each it adds.  The group is
(:move n), (:wrap n) or (:unwrap n), numbered as the text view numbers
them, or NIL; the level is the semantic level; the record is the
provenance of the edit.  A second value names the definition and the
level: (:definition definition :level level)."
  (let ((description (source-description base script))
        (entries '()))
    (dolist (change (description-changes description))
      (flet ((add (base target)
               (push (list :kind (change-kind change) :base base :target target
                           :group (change-group change) :level (change-level change)
                           :record (change-record change))
                     entries)))
        (case (change-kind change)
          (:layout (when layout (add (first (change-base change)) (first (change-target change)))))
          (:delete (dolist (range (change-base change)) (add range nil)))
          (:insert (dolist (range (change-target change)) (add nil range)))
          (t (add (first (change-base change)) (first (change-target change)))))))
    (values (nreverse entries)
            (list :definition (description-definition description)
                  :level (description-level description)))))

;;; RENDER-SOURCE-DIFF.

(defun mark-number (mark)
  "The number of the move MARK, a pair (kind . change), shows, or NIL."
  (and (member (car mark) '(:move-from :move-to))
       (cdr mark)
       (second (change-group (cdr mark)))))

(defun text-styles (part)
  "The marks of PART as the text view takes them: pairs (kind . number)."
  (mapcar (lambda (mark) (cons (car mark) (mark-number mark))) (part-marks part)))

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
                                    (layout (push (cons :delete (cdr style)) shown))
                                    (t (return-from shown-styles :hidden))))
                 (:space-old (when (and layout (not (inside #'base-only-p)))
                               (push (cons :delete (cdr style)) shown)))
                 (:layout-new (when (and layout (not (inside #'target-only-p)))
                                (push (cons :insert (cdr style)) shown)))
                 (t (push style shown)))))
    shown))

(defun open-mark (style colour)
  "The text that starts a mark of STYLE, plain or in COLOUR.  The label of
STYLE is the number of a move, and in the view of a merge the letter of
the side the change came from as well (src/merge-view.lisp).  A mark of a
conflict, :CONFLICT, writes no text of its own: its lines are pieces."
  (destructuring-bind (kind . label) style
    (if colour
        (format nil "~C[~Am~@[<~A>~]" (code-char 27)
                (ecase kind
                  ((:delete) 31) ((:insert) 32) ((:move-from :move-to) 36) ((:wrap :unwrap) 35)
                  ((:conflict) 33))
                (and (not (eq kind :conflict)) label))
        (ecase kind
          (:delete (format nil "[-~@[~A ~]" label))
          (:insert (format nil "{+~@[~A ~]" label))
          (:move-from (format nil "[<~A " label))
          (:move-to (format nil "{>~A " label))
          (:wrap (format nil "{&~@[~A ~]" label))
          (:unwrap (format nil "[&~@[~A ~]" label))
          (:conflict "")))))

(defun close-mark (style colour)
  "The text that ends a mark of STYLE, plain; in COLOUR, the reset."
  (if colour
      (format nil "~C[0m" (code-char 27))
      (ecase (car style)
        (:delete "-]")
        (:insert "+}")
        (:move-from "<]")
        (:move-to ">}")
        (:wrap "&}")
        (:unwrap "&]")
        (:conflict ""))))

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
             (push (cons (make-string 1 :initial-element char :element-type 'character) style) cells)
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


(defun logical-lines (parts layout base-starts target-starts
                      &optional (marks-of #'text-styles) (side-marks #'side-styles))
  "PARTS, the parts of a description, as the rows of the side-by-side
view, with the marks MARKS-OF gives a part, as SIDE-MARKS gives them for
each side: a vector of property lists, one for each line the two sides share
and one for each run of lines that differ, with :BASE and :TARGET the
lines of each side, as lists of pieces, :CHANGED true when a mark shows,
and :BASE-LINE and :TARGET-LINE where it starts."
  (let ((merged '())
        (line '()))
    ;; Lines of the view, cut only at line ends in text of both sides.
    (dolist (part parts)
      (let ((text (part-text part))
            (base (part-base-start part))
            (target (part-target-start part)))
        (if (part-marks part)
            (push (list text (funcall marks-of part) base target) line)
            (let ((start 0)
                  (index 0))
              (loop while (< index (length text))
                    do (let ((end (line-end-at text index)))
                         (if (plusp end)
                             (let ((piece (subseq text start (+ index end))))
                               (push (list piece nil base target) line)
                               (incf base (code-point-length piece))
                               (incf target (code-point-length piece))
                               (push (nreverse line) merged)
                               (setf line '()
                                     index (+ index end)
                                     start index))
                             (incf index))))
              (when (< start (length text))
                (push (list (subseq text start) nil base target) line))))))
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
                                   collect (list text (funcall side-marks styles side layout)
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

(defun render-side-by-side (parts stream colour context width layout base-starts target-starts)
  "Write the side-by-side view of PARTS."
  (let* ((column (max 1 (floor (- width 3) 2)))
         (logical (logical-lines parts layout base-starts target-starts))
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

(defun side-texts (parts)
  "Two values: the text of the base and the text of the target, from
PARTS."
  (values (with-output-to-string (out nil :element-type 'character)
            (dolist (part parts)
              (when (part-base-start part) (write-string (part-text part) out))))
          (with-output-to-string (out nil :element-type 'character)
            (dolist (part parts)
              (when (part-target-start part) (write-string (part-text part) out))))))

(defun check-text-options (style context width)
  (unless (member style '(:inline :side-by-side))
    (error 'structural-diff-type-error :datum style :expected-type '(member :inline :side-by-side)))
  (unless (typep context '(or null (integer 0)))
    (error 'structural-diff-type-error :datum context :expected-type '(or null (integer 0))))
  (unless (typep width '(integer 5))
    (error 'structural-diff-type-error :datum width :expected-type '(integer 5))))

(defun render-source-diff (base script &key (style :inline) colour (context 3) layout
                                            (width 160) stream)
  "Show SCRIPT, an edit script or a list of edits, on the source BASE, a
string or a tree READ-SOURCE made, as text: to STREAM when it is given,
returning NIL, and as a new string, which is returned, when it is not.

The first line names the definition and the level the diff was made with
and counts the changes.  STYLE :INLINE then shows the base text with each
change marked where it is: [-x-] for text deleted, {+x+} for text
inserted, [<1 x<] where move 1 takes x from and {>1 x>} where it lands,
{&x&} for the own text of a node a wrap puts around others and [&x&] for
that of a node an unwrap takes away, with the moves numbered from 1 in
the order of the script.  A replace is a deletion and an insertion, and a
changed comment the same.  STYLE :SIDE-BY-SIDE shows the base on the
left and the target on the right, in columns that together take WIDTH
characters, lined up where the two have the same lines.  With COLOUR
true, ANSI colours stand for the marks: red for deleted, green for
inserted, cyan for moved, with the move's number as <1>, and magenta for
a wrap or an unwrap.  With CONTEXT a number, only the lines that changed
are shown, with CONTEXT lines around them, in hunks headed @@ -line,count
+line,count @@ in the base and the target; with CONTEXT NIL the whole
text is shown.  Changes of white space alone, the layout level 1 sets
aside, show only when LAYOUT is true; otherwise the target's layout is
shown unmarked.  An error of type EDIT-ERROR is signalled when the edits
don't fit BASE, and one of type STRUCTURAL-DIFF-TYPE-ERROR when an
argument is of the wrong type."
  (check-text-options style context width)
  (let ((description (source-description base script)))
    (flet ((render (out)
             (write-text description out style colour context layout width)))
      (if stream
          (progn (render stream) nil)
          (with-output-to-string (out nil :element-type 'character)
            (render out))))))

(defun write-text (description stream style colour context layout width)
  "Write the text view of DESCRIPTION, a description of source, to STREAM."
  (let ((parts (description-parts description)))
    (multiple-value-bind (base-text target-text) (side-texts parts)
      (let ((base-starts (line-starts base-text (code-point-offsets base-text)))
            (target-starts (line-starts target-text (code-point-offsets target-text))))
        (write-line (summary description layout) stream)
        (if (eq style :inline)
            (render-inline (loop for part in parts
                                 for shown = (shown-styles (text-styles part) layout)
                                 unless (eq shown :hidden)
                                   collect (list (part-text part) (reverse shown)
                                                 (part-base-start part) (part-target-start part)))
                           stream colour context base-starts target-starts)
            (render-side-by-side parts stream colour context width layout
                                 base-starts target-starts))))))

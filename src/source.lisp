;;;; src/source.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The source front end: READ-SOURCE reads Common Lisp source text into a
;;;; tree of nodes that keeps every character, and WRITE-SOURCE writes the
;;;; tree back to the same text.  Nothing is evaluated and nothing is
;;;; interned: a token stays the text it was.
;;;;
;;;; The reader follows the standard syntax of the HyperSpec, sections 2.1
;;;; to 2.4, with the standard readtable.  It does not call CL:READ.
;;;;
;;;;   text                         kind                 label            children
;;;;   the whole text               :source              none             the top-level forms
;;;;   ( ... )                      :list                none             the elements
;;;;   ( ... . x)                   :dotted-list         none             the elements, then the tail
;;;;   #( ... ), #3( ... )          :vector              "#(", "#3("      the elements
;;;;   a symbol token, #:foo        :symbol              the token        none
;;;;   a number token, #x1F, #3r12  :number              the token        none
;;;;   "..."                        :string              the text         none
;;;;   #\a, #\Space                 :character           the text         none
;;;;   #*101                        :bit-vector          the text         none
;;;;   #1#                          :label-reference     the text         none
;;;;   'x                           :quote               "'"              x
;;;;   `x                           :quasiquote          "`"              x
;;;;   ,x                           :unquote             ","              x
;;;;   ,@x and ,.x                  :unquote-splicing    ",@" or ",."     x
;;;;   #'x                          :function            "#'"             x
;;;;   #.x                          :read-eval           "#."             x
;;;;   #+f x, #-f x                 :reader-conditional  "#+" or "#-"     f, x
;;;;   #2A x                        :array               "#2A"            x
;;;;   #C x                         :complex             "#C"             x
;;;;   #S x                         :structure           "#S"             x
;;;;   #P x                         :pathname            "#P"             x
;;;;   #1= x                        :label-definition    "#1="            x
;;;;   what can't be read           :opaque              the text         none
;;;;
;;;; A label is the text exactly as it was written, so "FOO" and "foo" are
;;;; different labels, and so are "#x1F" and "#X1f".  Telling those apart
;;;; or not is for the semantic levels above layout.
;;;;
;;;; Trivia is the white space and the comments.  A node's trivia is NIL or
;;;; a property list with up to three keys, each holding a list of pieces:
;;;;
;;;;   :before  what comes before the node; for the root, the comments that
;;;;            open the text, up to the last blank line after them, so
;;;;            that they belong to the file and not to its first form
;;;;   :dot     in a dotted list, what comes before the dot
;;;;   :end     in a list, a vector or the root, what comes before the
;;;;            closing parenthesis or the end of the text
;;;;
;;;; A piece is a list of a keyword and a string: (:whitespace " "),
;;;; (:comment "; why"), (:block-comment "#| ... |#") or
;;;; (:byte-order-mark "<U+FEFF>").  A line comment's piece ends before the
;;;; line end, which starts the next piece.  Trivia is plain data, so it
;;;; compares with EQUAL and prints readably.
;;;;
;;;; A source range is a list of six integers: the offset where the node
;;;; starts, the offset where it ends (not part of the node), and the line
;;;; and column of each.  Offsets and columns count code points, lines
;;;; count from 1 and columns from 0.  A line ends at a line feed, at a
;;;; carriage return and line feed, or at a carriage return on its own.  A
;;;; node's range leaves out its :before trivia and holds all the rest,
;;;; but the root's range is the whole text.
;;;;
;;;; Code points are counted and not characters because some
;;;; implementations keep a string in UTF-16, and a code point above
;;;; #xFFFF is two characters there and one elsewhere.  A high surrogate
;;;; followed by a low one counts as the one code point the two stand for,
;;;; the same rule as for hashing (src/nodes.lisp).
;;;;
;;;; What the reader can't read is kept as a node of kind :opaque, and
;;;; DIFF-FALLBACK is signalled for it.  Inside a list it runs from where
;;;; the trouble starts to just before the parenthesis that closes the
;;;; list.  At top level it runs to the next line that starts with an open
;;;; parenthesis, or to the end of the text.  White space at its end is
;;;; left out of it.  The scan that finds the closing parenthesis skips
;;;; strings, escapes, |...|, comments and #\x, so one bad form can't
;;;; swallow the rest of the text.
;;;;
;;;; Children are read in a loop and the walk recurses only on nesting.

(in-package #:cl-structural-diff/source)

;;; Source ranges.

(defun check-range (range)
  "RANGE, after checking that it is a source range: a list of six
non-negative integers."
  (unless (loop for tail = range then (cdr tail)
                for count from 0
                while (consp tail)
                always (typep (car tail) '(integer 0))
                finally (return (and (null tail) (= count 6))))
    (error 'structural-diff-type-error :datum range
                                       :expected-type '(cons (integer 0))))
  range)

(defun source-range-start (range)
  "The offset, in code points, where the source range RANGE starts."
  (first (check-range range)))

(defun source-range-end (range)
  "The offset, in code points, where the source range RANGE ends: the
first code point after it."
  (second (check-range range)))

(defun source-range-start-line (range)
  "The line, counted from 1, where the source range RANGE starts."
  (third (check-range range)))

(defun source-range-start-column (range)
  "The column, in code points from 0, where the source range RANGE starts."
  (fourth (check-range range)))

(defun source-range-end-line (range)
  "The line, counted from 1, where the source range RANGE ends."
  (fifth (check-range range)))

(defun source-range-end-column (range)
  "The column, in code points from 0, where the source range RANGE ends."
  (sixth (check-range range)))

;;; The text being read.

(defvar *text* ""
  "The string being read.")

(defvar *length* 0
  "The length of *TEXT*, in characters.")

(defvar *offsets* #()
  "For each index into *TEXT*, and for its length, the offset in code
points of the character there.")

(defvar *line-starts* #()
  "The offsets, in code points, where the lines of *TEXT* start, in order.")

(defun code-point-offsets (text)
  "A vector that gives, for each index into TEXT and for its length, the
number of code points before it.  The low half of a surrogate pair gets
the offset of its pair."
  (let* ((length (length text))
         (offsets (make-array (1+ length)))
         (index 0)
         (count 0))
    (loop while (< index length)
          do (let ((next (nth-value 1 (code-point-at text index length))))
               (loop for i from index below next
                     do (setf (aref offsets i) count))
               (setf index next)
               (incf count)))
    (setf (aref offsets length) count)
    offsets))

(defun line-starts (text offsets)
  "The offsets in code points where the lines of TEXT start, as a vector."
  (let ((starts (list 0))
        (length (length text)))
    (dotimes (index length)
      (let ((char (char text index)))
        (when (or (char= char #\Linefeed)
                  (and (char= char #\Return)
                       (or (= (1+ index) length)
                           (char/= (char text (1+ index)) #\Linefeed))))
          (push (aref offsets (1+ index)) starts))))
    (coerce (nreverse starts) 'vector)))

(defun line-and-column (offset)
  "Two values: the line, from 1, and the column, from 0, of the code point
offset OFFSET in *TEXT*."
  (let ((low 0)
        (high (1- (length *line-starts*))))
    ;; The last line start at or before OFFSET.
    (loop while (< low high)
          do (let ((middle (ceiling (+ low high) 2)))
               (if (<= (aref *line-starts* middle) offset)
                   (setf low middle)
                   (setf high (1- middle)))))
    (values (1+ low) (- offset (aref *line-starts* low)))))

(defun range-between (start end)
  "The source range from the index START to the index END of *TEXT*."
  (let ((from (aref *offsets* start))
        (to (aref *offsets* end)))
    (multiple-value-bind (start-line start-column) (line-and-column from)
      (multiple-value-bind (end-line end-column) (line-and-column to)
        (list from to start-line start-column end-line end-column)))))

;;; Characters.

(defun whitespace-char-p (char)
  "True if CHAR is white space in standard syntax: tab, line feed, page,
carriage return or space."
  (member (char-code char) '(9 10 12 13 32)))

(defun terminating-char-p (char)
  "True if CHAR is a terminating macro character in standard syntax."
  (find char "\"'(),;`"))

(defun ends-token-p (index)
  "True if a token can't go on at INDEX of *TEXT*: the end of the text,
white space or a terminating macro character."
  (or (>= index *length*)
      (whitespace-char-p (char *text* index))
      (terminating-char-p (char *text* index))))

(defun line-end-p (char)
  "True if CHAR ends a line: a line feed or a carriage return."
  (or (char= char #\Linefeed) (char= char #\Return)))

;;; Failure.
;;;
;;; NOT-READABLE is signalled where the reader meets what it can't read.
;;; The list being read catches it and keeps the rest of the list as
;;; opaque text.  NOT-READABLE-TO-END is signalled when the text ends
;;; inside something; no list can recover from that, so only the top
;;; level catches it.  Neither leaves this file.

(define-condition not-readable (error)
  ((reason :initarg :reason :reader not-readable-reason))
  (:documentation "The reader met something it can't read."))

(define-condition not-readable-to-end (not-readable)
  ()
  (:default-initargs :reason :unparseable)
  (:documentation "The text ends inside a form."))

(defun fail (&optional (reason :unparseable))
  "Signal that the reader can't read what it is at, for REASON."
  (error 'not-readable :reason reason))

(defun fail-to-end ()
  "Signal that the text ends inside a form."
  (error 'not-readable-to-end))

;;; Trivia.

(defun block-comment-end (start)
  "The index after the block comment that starts at START of *TEXT*, with
#| at START, or NIL when the comment has no end.  Block comments nest."
  (let ((depth 0)
        (index start))
    (loop
      (when (>= (1+ index) *length*)
        (return nil))
      (let ((char (char *text* index))
            (next (char *text* (1+ index))))
        (cond ((and (char= char #\#) (char= next #\|))
               (incf depth)
               (incf index 2))
              ((and (char= char #\|) (char= next #\#))
               (decf depth)
               (incf index 2)
               (when (zerop depth)
                 (return index)))
              (t (incf index)))))))

(defun scan-trivia (start)
  "Two values: the pieces of trivia from START of *TEXT*, and the index
after them.  An unended block comment is not trivia, and the scan stops
before it."
  (let ((pieces '())
        (index start))
    (loop
      (when (>= index *length*)
        (return))
      (let ((char (char *text* index))
            (from index))
        (cond ((and (zerop index) (= (char-code char) #xFEFF))
               (incf index)
               (push (list :byte-order-mark (subseq *text* from index)) pieces))
              ((whitespace-char-p char)
               (loop while (and (< index *length*) (whitespace-char-p (char *text* index)))
                     do (incf index))
               (push (list :whitespace (subseq *text* from index)) pieces))
              ((char= char #\;)
               (loop while (and (< index *length*) (not (line-end-p (char *text* index))))
                     do (incf index))
               (push (list :comment (subseq *text* from index)) pieces))
              ((and (char= char #\#)
                    (< (1+ index) *length*)
                    (char= (char *text* (1+ index)) #\|)
                    (block-comment-end index))
               (setf index (block-comment-end index))
               (push (list :block-comment (subseq *text* from index)) pieces))
              (t (return)))))
    (values (nreverse pieces) index)))

(defun make-trivia (&key before dot end)
  "The trivia of a node: a property list of the lists of pieces BEFORE,
DOT and END that are not empty, or NIL when all three are."
  (append (and before (list :before before))
          (and dot (list :dot dot))
          (and end (list :end end))))

;;; Tokens.

(defun token-end (start &optional escaped)
  "Two values: the index where the token that starts at START of *TEXT*
ends, and true if it has an escape character in it or ESCAPED is true.
The text ending inside |...| or after a backslash is a failure to the
end, and an invalid character outside escapes is a failure."
  (let ((index start))
    (loop
      (when (ends-token-p index)
        (return (values index escaped)))
      (let ((char (char *text* index)))
        (cond ((char= char #\\)
               (when (>= (1+ index) *length*)
                 (fail-to-end))
               (setf escaped t)
               (incf index 2))
              ((char= char #\|)
               (setf escaped t)
               (incf index)
               (loop
                 (when (>= index *length*)
                   (fail-to-end))
                 (let ((inner (char *text* index)))
                   (cond ((char= inner #\|)
                          (incf index)
                          (return))
                         ((char= inner #\\)
                          (when (>= (1+ index) *length*)
                            (fail-to-end))
                          (incf index 2))
                         (t (incf index))))))
              ;; Backspace and rubout are constituents with the trait
              ;; invalid (CLHS 2.1.4.2).
              ((member (char-code char) '(8 127))
               (fail))
              (t (incf index)))))))

(defun digits-p (string start end &optional (radix 10))
  "True if the characters of STRING from START to END are digits in RADIX,
and there is at least one."
  (and (< start end)
       (loop for index from start below end
             always (digit-char-p (char string index) radix))))

(defun sign-length (string start end)
  "1 if STRING has a sign at START, before END, and 0 if not."
  (if (and (< start end) (find (char string start) "+-")) 1 0))

(defun rational-syntax-p (string &optional (radix 10))
  "True if STRING is an integer or a ratio in RADIX, by the syntax of
CLHS 2.3.1, without the trailing decimal point."
  (let* ((end (length string))
         (start (sign-length string 0 end))
         (slash (position #\/ string :start start)))
    (if slash
        (and (digits-p string start slash radix)
             (digits-p string (1+ slash) end radix))
        (digits-p string start end radix))))

(defun float-syntax-p (string)
  "True if STRING is a float by the syntax of CLHS 2.3.1."
  (let* ((end (length string))
         (start (sign-length string 0 end))
         (marker (position-if (lambda (char) (find char "defslDEFSL")) string :start start)))
    (flet ((exponent-p ()
             (let ((from (1+ marker)))
               (digits-p string (+ from (sign-length string from end)) end)))
           (mantissa-p (end)
             ;; Digits, or digits and a point and digits, or a point and
             ;; digits.  NEEDS-AFTER says digits must follow the point.
             (let ((point (position #\. string :start start :end end)))
               (values (if point
                           (and (or (= point start) (digits-p string start point))
                                (or (= (1+ point) end) (digits-p string (1+ point) end)))
                           (digits-p string start end))
                       point))))
      (if marker
          (and (exponent-p)
               (multiple-value-bind (mantissa point) (mantissa-p marker)
                 (and mantissa
                      ;; A point needs a digit on one side of it.
                      (or (null point) (< start point) (< (1+ point) marker)))))
          (multiple-value-bind (mantissa point) (mantissa-p end)
            ;; With no exponent the point needs digits after it.
            (and mantissa point (< (1+ point) end)))))))

(defun number-syntax-p (string)
  "True if STRING, a token with no escapes, is a number in standard syntax
with the input radix 10 (CLHS 2.3.1)."
  (let ((end (length string)))
    (or (rational-syntax-p string)
        ;; An integer with a trailing decimal point.
        (and (> end 1)
             (char= (char string (1- end)) #\.)
             (let ((start (sign-length string 0 end)))
               (digits-p string start (1- end))))
        (float-syntax-p string))))

(defun read-token (start before)
  "The node of the token at START of *TEXT*, with the trivia BEFORE, and
the index after it."
  (multiple-value-bind (end escaped) (token-end start)
    (let ((text (subseq *text* start end)))
      (cond ((and (not escaped) (every (lambda (char) (char= char #\.)) text))
             ;; A token of dots alone (CLHS 2.3.3).
             (fail))
            (t (values (leaf (if (and (not escaped) (number-syntax-p text)) :number :symbol)
                             start end before)
                       end))))))

;;; Nodes.

(defun leaf (kind start end before)
  "A node of kind KIND whose label is the text from START to END, with the
trivia BEFORE."
  (make-node kind :label (subseq *text* start end)
                  :source-range (range-between start end)
                  :trivia (make-trivia :before before)))

(defun read-object-at (start)
  "Two values: the node of the object whose trivia starts at START of
*TEXT*, and the index after it.  The text ending there, or a closing
parenthesis, is a failure."
  (multiple-value-bind (before index) (scan-trivia start)
    (cond ((>= index *length*) (fail-to-end))
          ((char= (char *text* index) #\)) (fail))
          (t (read-object index before)))))

(defun read-prefixed (kind start label-end count before)
  "The node of kind KIND whose label is the text from START to LABEL-END,
followed by COUNT objects, with the trivia BEFORE, and the index after it."
  (let ((children '())
        (index label-end))
    (dotimes (i count)
      (multiple-value-bind (child next) (read-object-at index)
        (push child children)
        (setf index next)))
    (values (make-node kind :label (subseq *text* start label-end)
                            :children (nreverse children)
                            :source-range (range-between start index)
                            :trivia (make-trivia :before before))
            index)))

(defun read-string (start before)
  "The node of the string that starts at START of *TEXT*, and the index
after it."
  (let ((index (1+ start)))
    (loop
      (when (>= index *length*)
        (fail-to-end))
      (let ((char (char *text* index)))
        (cond ((char= char #\\) (incf index 2))
              ((char= char #\") (return))
              (t (incf index)))))
    (values (leaf :string start (1+ index) before) (1+ index))))

(defun dot-at-p (index)
  "True if a consing dot is at INDEX of *TEXT*: a dot that a token can't
go on from."
  (and (char= (char *text* index) #\.)
       (ends-token-p (1+ index))))

(defun closing-parenthesis (start)
  "The index of the parenthesis that closes the list *TEXT* is inside of at
START.  Strings, escapes, |...|, comments and #\\x are skipped.  The text
ending first is a failure to the end."
  (let ((depth 0)
        (index start))
    (loop
      (when (>= index *length*)
        (fail-to-end))
      (let ((char (char *text* index)))
        (cond ((char= char #\()
               (incf depth)
               (incf index))
              ((char= char #\))
               (when (zerop depth)
                 (return index))
               (decf depth)
               (incf index))
              ((char= char #\")
               (incf index)
               (loop
                 (when (>= index *length*)
                   (fail-to-end))
                 (let ((inner (char *text* index)))
                   (cond ((char= inner #\\) (incf index 2))
                         ((char= inner #\") (incf index) (return))
                         (t (incf index))))))
              ((char= char #\|)
               (incf index)
               (loop
                 (when (>= index *length*)
                   (fail-to-end))
                 (let ((inner (char *text* index)))
                   (cond ((char= inner #\\) (incf index 2))
                         ((char= inner #\|) (incf index) (return))
                         (t (incf index))))))
              ((char= char #\\)
               (incf index 2))
              ((char= char #\;)
               (loop while (and (< index *length*) (not (line-end-p (char *text* index))))
                     do (incf index)))
              ((and (char= char #\#) (< (1+ index) *length*)
                    (char= (char *text* (1+ index)) #\|))
               (setf index (or (block-comment-end index) (fail-to-end))))
              ((and (char= char #\#) (< (1+ index) *length*)
                    (char= (char *text* (1+ index)) #\\))
               (incf index 3))
              (t (incf index)))))))

(defun trim-end (end)
  "END, moved back over the white space before it.  It is called only with
the end of an opaque region, which starts with something other than white
space, so it stops there at the latest."
  (loop while (whitespace-char-p (char *text* (1- end)))
        do (decf end))
  end)

(defun opaque (start end before reason)
  "A node of kind :opaque for the text from START to END, with the trivia
BEFORE, after signalling DIFF-FALLBACK for REASON."
  (signal 'diff-fallback :reason reason :from :common-lisp :to :text)
  (leaf :opaque start end before))

(defun read-list (kind start label-end before)
  "The node of the list or vector whose label runs from START to
LABEL-END of *TEXT*, with its open parenthesis just before LABEL-END, and
the index after it.  KIND is :list or :vector; a list with a consing dot
becomes :dotted-list."
  (let ((children '())
        (dot nil)
        (end nil)
        (index label-end))
    (loop
      (multiple-value-bind (pieces at) (scan-trivia index)
        (when (>= at *length*)
          (fail-to-end))
        (when (char= (char *text* at) #\))
          (setf end pieces
                index (1+ at))
          (return))
        (handler-case
            (cond ((dot-at-p at)
                   (unless (and (eq kind :list) children)
                     (fail))
                   (multiple-value-bind (tail next) (read-object-at (1+ at))
                     (multiple-value-bind (after close) (scan-trivia next)
                       (unless (and (< close *length*) (char= (char *text* close) #\)))
                         (fail))
                       (push tail children)
                       (setf kind :dotted-list
                             dot pieces
                             end after
                             index (1+ close))
                       (return))))
                  (t (multiple-value-bind (child next) (read-object at pieces)
                       (push child children)
                       (setf index next))))
          (not-readable-to-end (condition)
            (error condition))
          (not-readable (condition)
            (let* ((close (closing-parenthesis at))
                   (stop (trim-end close)))
              (push (opaque at stop pieces (not-readable-reason condition)) children)
              (setf end (and (< stop close)
                             (list (list :whitespace (subseq *text* stop close))))
                    index (1+ close))
              (return))))))
    (values (make-node kind :label (and (eq kind :vector) (subseq *text* start label-end))
                            :children (nreverse children)
                            :source-range (range-between start index)
                            :trivia (make-trivia :before before :dot dot :end end))
            index)))

(defun read-dispatch (start before)
  "The node of the # construct at START of *TEXT*, and the index after it."
  (let ((index (1+ start)))
    (loop while (and (< index *length*) (digit-char-p (char *text* index)))
          do (incf index))
    (when (>= index *length*)
      (fail-to-end))
    (let* ((digits (< (1+ start) index))
           (char (char-downcase (char *text* index)))
           (after (1+ index)))
      ;; A number before a standard macro that takes none is an error.  A
      ;; number before a character the standard leaves undefined is part
      ;; of a macro this reader doesn't know, which the last clause below
      ;; reports.
      (when (and digits (find char "\\':.boxcsp+-"))
        (fail))
      (case char
        (#\\
         (when (>= after *length*)
           (fail-to-end))
         (let ((end (token-end (1+ after) t)))
           (values (leaf :character start end before) end)))
        (#\' (read-prefixed :function start after 1 before))
        (#\( (read-list :vector start after before))
        (#\*
         (multiple-value-bind (end escaped) (token-end after)
           (unless (and (not escaped)
                        (every (lambda (char) (find char "01")) (subseq *text* after end)))
             (fail))
           (values (leaf :bit-vector start end before) end)))
        (#\:
         (let ((end (token-end after)))
           (when (= end after)
             (fail))
           (values (leaf :symbol start end before) end)))
        (#\. (read-prefixed :read-eval start after 1 before))
        ((#\b #\o #\x #\r)
         (let ((radix (case char
                        (#\b 2)
                        (#\o 8)
                        (#\x 16)
                        (t (and digits (parse-integer *text* :start (1+ start) :end index))))))
           (multiple-value-bind (end escaped) (token-end after)
             (unless (and radix (<= 2 radix 36) (not escaped)
                          (rational-syntax-p (subseq *text* after end) radix))
               (fail))
             (values (leaf :number start end before) end))))
        (#\c (read-prefixed :complex start after 1 before))
        (#\a (read-prefixed :array start after 1 before))
        (#\s (read-prefixed :structure start after 1 before))
        (#\p (read-prefixed :pathname start after 1 before))
        (#\=
         (unless digits
           (fail))
         (read-prefixed :label-definition start after 1 before))
        (#\#
         (unless digits
           (fail))
         (values (leaf :label-reference start after before) after))
        ((#\+ #\-) (read-prefixed :reader-conditional start after 2 before))
        (t
         ;; White space, ), < and | after # are errors in standard syntax
         ;; (CLHS 2.4.8); every other character is a reader macro this
         ;; reader doesn't know.
         (fail (if (or (whitespace-char-p char) (find char ")<|"))
                   :unparseable
                   :unknown-reader-macro)))))))

(defun read-object (start before)
  "Two values: the node of the object that starts at START of *TEXT*, with
the trivia BEFORE, and the index after it.  START is not trivia, a
closing parenthesis or the end of the text."
  (let ((char (char *text* start)))
    (case char
      (#\( (read-list :list start (1+ start) before))
      (#\" (read-string start before))
      (#\' (read-prefixed :quote start (1+ start) 1 before))
      (#\` (read-prefixed :quasiquote start (1+ start) 1 before))
      (#\,
       (if (and (< (1+ start) *length*) (find (char *text* (1+ start)) "@."))
           (read-prefixed :unquote-splicing start (+ start 2) 1 before)
           (read-prefixed :unquote start (1+ start) 1 before)))
      (#\# (read-dispatch start before))
      (t (read-token start before)))))

;;; The top level.

(defun next-top-level-start (start)
  "The index of the next open parenthesis after START of *TEXT* that
starts a line, or the length of *TEXT* when there is none."
  (loop for index from (1+ start) below *length*
        when (and (char= (char *text* index) #\()
                  (line-end-p (char *text* (1- index))))
          return index
        finally (return *length*)))

(defun line-end-count (string)
  "The number of line ends in STRING: line feeds, carriage returns and the
two together counting once."
  (loop for index from 0 below (length string)
        for char = (char string index)
        count (or (char= char #\Linefeed)
                  (and (char= char #\Return)
                       (not (and (< (1+ index) (length string))
                                 (char= (char string (1+ index)) #\Linefeed)))))))

(defun opening-count (pieces)
  "How many of PIECES, the trivia before the first top-level form, open
the file: up to and including the last white space with a blank line in
it that comes after a comment, or none."
  (let ((count 0)
        (comment nil))
    (loop for piece in pieces
          for index from 1
          do (case (first piece)
               ((:comment :block-comment) (setf comment t))
               (:whitespace (when (and comment (>= (line-end-count (second piece)) 2))
                              (setf count index)))))
    count))

(defun read-text ()
  "The tree of *TEXT*.  The comments that open the text, with a blank line
after them, are the trivia before the root, so that they belong to the
file and not to its first form."
  (let ((children '())
        (opening nil)
        (end nil)
        (index 0))
    (loop
      (multiple-value-bind (pieces at) (scan-trivia index)
        (when (>= at *length*)
          (setf end pieces)
          (return))
        (when (null children)
          (let ((count (opening-count pieces)))
            (setf opening (subseq pieces 0 count)
                  pieces (nthcdr count pieces))))
        (handler-case
            (if (char= (char *text* at) #\))
                (fail)
                (multiple-value-bind (child next) (read-object at pieces)
                  (push child children)
                  (setf index next)))
          (not-readable (condition)
            (let ((stop (trim-end (next-top-level-start at))))
              (push (opaque at stop pieces (not-readable-reason condition)) children)
              (setf index stop))))))
    (make-node :source :children (nreverse children)
                       :source-range (range-between 0 *length*)
                       :trivia (make-trivia :before opening :end end))))

(defun read-source (text)
  "The tree of the Common Lisp source TEXT, a string: a node of kind
:source whose children are the top-level forms.  The tree keeps every
character of TEXT, and WRITE-SOURCE gives TEXT back.  Nothing is
evaluated and no symbol is interned.  What can't be read is kept as a
node of kind :opaque, and DIFF-FALLBACK is signalled for it.  See
src/source.lisp, or docs/source.md, for the kinds of node, the trivia and
the source ranges.  An error of type STRUCTURAL-DIFF-TYPE-ERROR is
signalled when TEXT is not a string."
  (unless (stringp text)
    (error 'structural-diff-type-error :datum text :expected-type 'string))
  (let* ((*text* (coerce text '(simple-array character (*))))
         (*length* (length *text*))
         (*offsets* (code-point-offsets *text*))
         (*line-starts* (line-starts *text* *offsets*)))
    (read-text)))

;;; UTF-8.

(defun decode-utf-8 (octets)
  "The string the vector of octets OCTETS holds in UTF-8.  A code point
past the implementation's characters becomes the two surrogates of
UTF-16.  An error of type SOURCE-ENCODING-ERROR is signalled at the first
octet that does not start a well-formed sequence (Unicode, table 3-7)."
  (let ((string (make-array (length octets) :element-type 'character :fill-pointer 0))
        (index 0)
        (length (length octets)))
    (flet ((octet (i low high)
             ;; The octet at I when it is from LOW to HIGH, or NIL.
             (and (< i length)
                  (<= low (aref octets i) high)
                  (aref octets i)))
           (put (code)
             (vector-push (or (code-char code)
                              (error 'source-encoding-error :offset index))
                          string)))
      (loop while (< index length)
            do (let* ((first (aref octets index))
                      (count (cond ((< first #x80) 1)
                                   ((<= #xC2 first #xDF) 2)
                                   ((<= #xE0 first #xEF) 3)
                                   ((<= #xF0 first #xF4) 4)
                                   (t 0)))
                      (second-low (case first (#xE0 #xA0) (#xF0 #x90) (t #x80)))
                      (second-high (case first (#xED #x9F) (#xF4 #x8F) (t #xBF)))
                      (code (if (= count 1)
                                first
                                (ldb (byte (- 7 count) 0) first))))
                 (when (zerop count)
                   (error 'source-encoding-error :offset index))
                 (loop for i from 1 below count
                       do (let ((next (octet (+ index i)
                                             (if (= i 1) second-low #x80)
                                             (if (= i 1) second-high #xBF))))
                            (unless next
                              (error 'source-encoding-error :offset index))
                            (setf code (logior (ash code 6) (logand next #x3F)))))
                 (if (< code char-code-limit)
                     (put code)
                     (let ((offset (- code #x10000)))
                       (put (+ #xD800 (ash offset -10)))
                       (put (+ #xDC00 (logand offset #x3FF)))))
                 (incf index count))))
    (coerce string '(simple-array character (*)))))

(defun encode-utf-8 (string)
  "The octets of STRING in UTF-8, a vector of (UNSIGNED-BYTE 8).  A pair of
UTF-16 surrogates, which DECODE-UTF-8 makes of a code point past the
implementation's characters, is that one code point."
  (let ((octets (make-array (length string) :element-type '(unsigned-byte 8)
                                            :adjustable t :fill-pointer 0))
        (index 0)
        (length (length string)))
    (flet ((put (octet) (vector-push-extend octet octets)))
      (loop while (< index length)
            do (let ((code (char-code (char string index))))
                 (incf index)
                 (when (and (<= #xD800 code #xDBFF) (< index length)
                            (<= #xDC00 (char-code (char string index)) #xDFFF))
                   (setf code (+ #x10000 (ash (- code #xD800) 10)
                                 (- (char-code (char string index)) #xDC00)))
                   (incf index))
                 (cond ((< code #x80) (put code))
                       ((< code #x800)
                        (put (logior #xC0 (ash code -6)))
                        (put (logior #x80 (logand code #x3F))))
                       ((< code #x10000)
                        (put (logior #xE0 (ash code -12)))
                        (put (logior #x80 (logand (ash code -6) #x3F)))
                        (put (logior #x80 (logand code #x3F))))
                       (t
                        (put (logior #xF0 (ash code -18)))
                        (put (logior #x80 (logand (ash code -12) #x3F)))
                        (put (logior #x80 (logand (ash code -6) #x3F)))
                        (put (logior #x80 (logand code #x3F))))))))
    (coerce octets '(simple-array (unsigned-byte 8) (*)))))

(defun read-source-file (pathname)
  "Two values: the tree of the Common Lisp source in the file PATHNAME,
read as UTF-8 by READ-SOURCE, and the text of the file.  The file is read
as octets and decoded by the library, so every implementation reads it
the same way.  An error of type SOURCE-ENCODING-ERROR is signalled when
the file is not well-formed UTF-8."
  (let ((text (with-open-file (in pathname :element-type '(unsigned-byte 8))
                (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
                  (read-sequence octets in)
                  (decode-utf-8 octets)))))
    (values (read-source text) text)))

;;; Writing back.

(defun write-pieces (pieces stream)
  "Write the text of each of PIECES, pieces of trivia, to STREAM."
  (dolist (piece pieces)
    (unless (and (consp piece) (consp (cdr piece)) (stringp (second piece)))
      (error 'structural-diff-type-error :datum piece :expected-type '(cons keyword (cons string))))
    (write-string (second piece) stream)))

(defun write-node (node stream)
  "Write NODE, a node READ-SOURCE could have made, to STREAM."
  (unless (typep node 'node)
    (error 'structural-diff-type-error :datum node :expected-type 'node))
  (let ((trivia (node-trivia node))
        (label (node-label node))
        (children (node-children node)))
    (unless (or (null label) (stringp label))
      (error 'structural-diff-type-error :datum label :expected-type '(or null string)))
    (write-pieces (getf trivia :before) stream)
    (case (node-kind node)
      (:source
       (loop for child across children
             do (write-node child stream)))
      ((:list :dotted-list :vector)
       (write-string (or label "(") stream)
       (let ((last (1- (length children))))
         (loop for child across children
               for index from 0
               do (when (and (eq (node-kind node) :dotted-list) (= index last))
                    (write-pieces (getf trivia :dot) stream)
                    (write-char #\. stream))
                  (write-node child stream)))
       (write-pieces (getf trivia :end) stream)
       (write-char #\) stream))
      (t
       (when label
         (write-string label stream))
       (loop for child across children
             do (write-node child stream))))
    (unless (member (node-kind node) '(:list :dotted-list :vector))
      (write-pieces (getf trivia :end) stream))))

(defun write-source (tree &optional stream)
  "Write TREE, a tree READ-SOURCE made, or one made from such trees, back
to text: to STREAM when it is given, returning NIL, and to a new string,
which is returned, when it is not.  The text of a tree READ-SOURCE made
is the text it was read from, exactly.  An error of type
STRUCTURAL-DIFF-TYPE-ERROR is signalled when a node is not a node, when a
label is neither NIL nor a string, and when a piece of trivia is not a
list of a keyword and a string."
  (if stream
      (progn (write-node tree stream) nil)
      (with-output-to-string (out nil :element-type 'character)
        (write-node tree out))))

(defun round-trip-difference (back text)
  "T if the strings BACK and TEXT are the same.  When they are not, NIL and,
as a second value, the offset in code points of the first place in TEXT
where they differ."
  (let ((index (mismatch back text)))
    (if index
        (values nil (aref (code-point-offsets text) (min index (length text))))
        t)))

(defun round-trip-p (text)
  "True if TEXT, a string of Common Lisp source, reads with READ-SOURCE
and writes back with WRITE-SOURCE to exactly TEXT.  When it does not,
return NIL and, as a second value, the offset in code points of the
first place where the two differ.  It needs no test framework, so it can
be called from any, or from none.  An error of type
STRUCTURAL-DIFF-TYPE-ERROR is signalled when TEXT is not a string."
  (unless (stringp text)
    (error 'structural-diff-type-error :datum text :expected-type 'string))
  (round-trip-difference (write-source (read-source text)) text))

;;;; tests/generators/source.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Random source text.  RANDOM-SOURCE makes a description of a tree of
;;;; source, and SOURCE-TEXT prints the description as text, the way a
;;;; person could have written it.  Neither uses the library, so the tests
;;;; can hold what the library reads from the text against the description
;;;; the text was printed from.
;;;;
;;;; A description is a list (kind label children before dot end): the
;;;; kind and label the library's reader should give the node, a list of
;;;; the descriptions of its children, and its trivia, three lists of
;;;; pieces as the reader gives them (docs/source.md).
;;;;
;;;; The text is made so that the standard reader would read it as
;;;; described: tokens are kept apart by white space, a line comment is
;;;; followed by a line end, and a block comment never follows a token.
;;;; With STANDARD, only the syntax CL:READ reads with nothing defined and
;;;; nothing evaluated is used (lists, plain symbols, integers, plain
;;;; strings, quote, function and vectors), and there are no comments, so
;;;; the tests can compare with what CL:READ gives.

(in-package #:cl-structural-diff/generators)

(defun text-of-codes (&rest codes)
  "A string of CODES, a list of code points.  A code point the
implementation has no character for becomes the two surrogates of
UTF-16."
  (let ((characters '()))
    (dolist (code codes)
      (if (< code char-code-limit)
          (push (code-char code) characters)
          (let ((offset (- code #x10000)))
            (push (code-char (+ #xD800 (ash offset -10))) characters)
            (push (code-char (+ #xDC00 (logand offset #x3FF))) characters))))
    (coerce (nreverse characters) '(vector character))))

(defun join (&rest strings)
  "The strings STRINGS, one after the other."
  (apply #'concatenate '(vector character) strings))

(defparameter *source-pools*
  (list
   :symbol (list "foo" "bar" "FOO" "a-b" "*x*" "+" "-" "1+" "x.y" "nil"
                 "pkg:sym" "pkg::sym" ":key" "|a b|" "a\\ b" "|(|" "#:g"
                 (text-of-codes 955) (text-of-codes #x1D465 #x2032))
   :number (list "1" "-2" "+3" "1/2" "-3/4" "1.5" ".5" "+.5" "1." "6.02D23"
                 "1e10" "1.5f-3" "#x1F" "#X1f" "#b101" "#o17" "#36rZZ")
   :string (list "\"\"" "\"a\"" "\"a\\\"b\"" (join "\"two" (string #\Newline) "lines\"")
                 "\"(\"" "\";no\"" (join "\"" (text-of-codes 955 #x1D465) "\""))
   :character (list "#\\a" "#\\Space" "#\\(" "#\\)" "#\\\\" "#\\;" "#\\\""
                    (join "#\\" (text-of-codes 955)))
   :bit-vector (list "#*101" "#*")
   :label-reference (list "#1#" "#23#")
   :opaque (list "#?x" "#{a b}" "#[1 \"]\" 2]" "#!(y \"z)\") w" "#<thing>" "#d1"))
  "For each kind of leaf, the texts a leaf of that kind is drawn from.")

(defparameter *standard-pools*
  (list :symbol (list "foo" "bar" "a-b" "*x*" "+")
        :number (list "0" "1" "-2" "42")
        :string (list "\"\"" "\"a\"" "\"two words\""))
  "The pools for STANDARD text.")

(defparameter *prefixes*
  '((:quote "'" 1) (:quasiquote "`" 1) (:unquote "," 1) (:unquote-splicing ",@" 1)
    (:unquote-splicing ",." 1) (:function "#'" 1) (:read-eval "#." 1)
    (:reader-conditional "#+" 2) (:reader-conditional "#-" 2) (:array "#2A" 1)
    (:array "#0a" 1) (:complex "#C" 1) (:structure "#S" 1) (:pathname "#p" 1)
    (:label-definition "#1=" 1) (:label-definition "#23=" 1))
  "The prefixed kinds: the kind, the label and how many objects follow.")

(defparameter *standard-prefixes*
  '((:quote "'" 1) (:function "#'" 1))
  "The prefixed kinds for STANDARD text.")

(defun pick (rng list)
  "An element of LIST, each equally likely."
  (nth (rng-below rng (length list)) list))

(defun random-whitespace (rng &key line-end)
  "A piece of white space.  With LINE-END it starts with a line end."
  (list :whitespace
        (pick rng (if line-end
                      (list (string #\Linefeed)
                            (coerce (list #\Return #\Linefeed) '(vector character))
                            (string #\Return)
                            (join (string #\Linefeed) "  "))
                      (list " " "  " (string #\Tab) (string #\Page) (string #\Linefeed)
                            (coerce (list #\Return #\Linefeed) '(vector character))
                            (join " " (string #\Linefeed) "  "))))))

(defun random-trivia (rng &key space at-end standard)
  "A list of pieces of trivia.  SPACE says how it starts: with T it starts
with white space, with :OR-EMPTY it is empty or starts with white space,
and with NIL it is anything, perhaps empty.  With AT-END it may end with a
line comment, because nothing follows it.  With STANDARD it is white space
or nothing."
  (let ((pieces '())
        (last nil))
    (when (and (eq space :or-empty) (zerop (rng-below rng 2)))
      (return-from random-trivia '()))
    (when space
      (push (random-whitespace rng) pieces)
      (setf last :whitespace))
    (when standard
      (return-from random-trivia
        (or pieces (and (zerop (rng-below rng 2)) (list (random-whitespace rng))))))
    (loop repeat (rng-below rng 4)
          do (case (rng-below rng 3)
               (0 (unless (eq last :whitespace)
                    (push (random-whitespace rng) pieces)
                    (setf last :whitespace)))
               (1 (push (list :comment (pick rng (list ";" "; c" ";;; why" (join "; " (text-of-codes 955)))))
                        pieces)
                  (push (random-whitespace rng :line-end t) pieces)
                  (setf last :whitespace))
               (t (push (list :block-comment (pick rng (list "#||#" "#| b |#" "#|a #|n|# b|#")))
                        pieces)
                  (setf last :block-comment))))
    (when (and at-end (zerop (rng-below rng 3)))
      (push (list :comment "; last") pieces))
    (nreverse pieces)))

(defun random-leaf (rng pools before)
  "The description of a random leaf from POOLS, with the trivia BEFORE."
  (let ((kind (pick rng (loop for (key) on pools by #'cddr
                              unless (eq key :opaque) collect key))))
    (list kind (pick rng (getf pools kind)) '() before nil nil)))

(defun random-node (rng size before standard)
  "The description of a random node of at most SIZE nodes, with the trivia
BEFORE."
  (let ((pools (if standard *standard-pools* *source-pools*))
        (shape (rng-below rng 8)))
    (cond ((or (< size 2) (< shape 3))
           (random-leaf rng pools before))
          ((< shape 6)
           (let ((dotted (and (not standard) (zerop (rng-below rng 4))))
                 (vector (and (zerop (rng-below rng 5)))))
             (if (and dotted (not vector))
                 (random-dotted rng (1- size) before)
                 (random-list rng (if vector :vector :list) (1- size) before standard))))
          (t
           (destructuring-bind (kind label count)
               (pick rng (if standard *standard-prefixes* *prefixes*))
             (let ((children '())
                   (budget (1- size)))
               (dotimes (i count)
                 (let ((share (max 1 (floor budget (- count i)))))
                   (decf budget share)
                   ;; After a comma a child must not start with @ or a
                   ;; dot, so it gets a space; after the first object of
                   ;; #+ and #- the second needs one.
                   (push (random-node rng share
                                      (random-trivia rng :space (or (plusp i) (string= label ","))
                                                         :standard standard)
                                      standard)
                         children)))
               (list kind label (nreverse children) before nil nil)))))))

(defun random-elements (rng budget standard)
  "A list of descriptions of random nodes with at most BUDGET nodes between
them, each but the first with trivia that starts with white space."
  (let ((elements '()))
    (loop while (and (plusp budget) (plusp (rng-below rng 6)))
          do (let ((share (1+ (rng-below rng budget))))
               (decf budget share)
               (push (random-node rng share
                                  (random-trivia rng :space (and elements t) :standard standard)
                                  standard)
                     elements)))
    (nreverse elements)))

(defun random-list (rng kind budget before standard)
  "The description of a random list or vector."
  (let* ((elements (random-elements rng budget standard))
         (label (and (eq kind :vector) (pick rng (if standard (list "#(") (list "#(" "#2("))))))
    (if (and (not standard) (zerop (rng-below rng 6)))
        ;; Something the reader can't read, which then runs to the end of
        ;; the list, so it comes last, with only white space after it.
        (list kind label
              (append elements
                      (list (list :opaque (pick rng (getf *source-pools* :opaque)) '()
                                  (random-trivia rng :space (and elements t)) nil nil)))
              before nil
              (and (zerop (rng-below rng 2)) (list (random-whitespace rng))))
        (list kind label elements before nil
              (random-trivia rng :space (and elements :or-empty) :standard standard)))))

(defun random-dotted (rng budget before)
  "The description of a random dotted list."
  (let* ((elements (or (random-elements rng (1- budget) nil)
                       (list (random-node rng 1 '() nil))))
         (tail (random-node rng (max 1 (floor budget 3))
                            (random-trivia rng :space t) nil)))
    (list :dotted-list nil (append elements (list tail)) before
          (cons (list :whitespace " ") (rest (random-trivia rng :space t)))
          (random-trivia rng :space :or-empty))))

(defun random-source (rng size &key standard)
  "The description of a random text of source with at most SIZE nodes, a
node of kind :source whose children are its top-level forms.  With
STANDARD it uses only the syntax CL:READ reads with nothing defined and
nothing evaluated, and no comments."
  (let* ((forms (random-elements rng (max 0 (1- size)) standard))
         (end (random-trivia rng :space (and forms :or-empty) :at-end (not standard) :standard standard)))
    (when (and (not standard) (zerop (rng-below rng 5)))
      ;; A byte order mark at the very start.
      (let ((mark (list :byte-order-mark (text-of-codes #xFEFF))))
        (if forms
            (push mark (fourth (first forms)))
            (push mark end))))
    (when (and forms (not standard) (zerop (rng-below rng 6)))
      ;; Something the reader can't read at top level, which then runs to
      ;; the end of the text, so it comes last, with white space after it.
      (setf forms (append forms
                          (list (list :opaque (pick rng (getf *source-pools* :opaque)) '()
                                      (list (random-whitespace rng :line-end t)) nil nil)))
            end (and (zerop (rng-below rng 2)) (list (random-whitespace rng)))))
    (list :source nil forms nil nil end)))

(defun code-point-length (string)
  "The number of code points in STRING: a high surrogate followed by a low
one is one."
  (let ((count 0)
        (index 0)
        (length (length string)))
    (loop while (< index length)
          do (if (and (< (1+ index) length)
                      (<= #xD800 (char-code (char string index)) #xDBFF)
                      (<= #xDC00 (char-code (char string (1+ index))) #xDFFF))
                 (incf index 2)
                 (incf index))
             (incf count))
    count))

(defun source-text (description)
  "Two values: the text DESCRIPTION, from RANDOM-SOURCE, stands for, and a
list of the start and end of every node in it, in code points, the root
first and the others in the order a reader meets them.  A node starts
after its :before trivia."
  (let ((offset 0)
        (ranges '()))
    (values
     (with-output-to-string (out nil :element-type 'character)
       (labels ((put (string)
                  (write-string string out)
                  (incf offset (code-point-length string)))
                (put-pieces (pieces)
                  (dolist (piece pieces)
                    (put (second piece))))
                (put-node (node)
                  (destructuring-bind (kind label children before dot end) node
                    (put-pieces before)
                    (let ((cell (list offset nil))
                          (last (1- (length children))))
                      (push cell ranges)
                      (when (member kind '(:list :dotted-list))
                        (put "("))
                      (when label
                        (put label))
                      (loop for child in children
                            for index from 0
                            do (when (and (eq kind :dotted-list) (= index last))
                                 (put-pieces dot)
                                 (put "."))
                               (put-node child))
                      (put-pieces end)
                      (when (member kind '(:list :dotted-list :vector))
                        (put ")"))
                      (setf (second cell) offset)))))
         (put-node description)))
     (nreverse ranges))))

;;; Pairs of texts.

(defun description-at (description path)
  "The description at PATH, a list of child indexes, under DESCRIPTION."
  (dolist (index path description)
    (setf description (nth index (third description)))))

(defun update-at (description path function)
  "DESCRIPTION with the description at PATH replaced by what FUNCTION makes
of it."
  (if (null path)
      (funcall function description)
      (list* (first description) (second description)
             (loop for child in (third description)
                   for index from 0
                   collect (if (= index (first path))
                               (update-at child (rest path) function)
                               child))
             (cdddr description))))

(defun with-children (description path function)
  "DESCRIPTION with the children of the description at PATH replaced by
what FUNCTION makes of them."
  (update-at description path
             (lambda (node)
               (list* (first node) (second node) (funcall function (third node))
                      (cdddr node)))))

(defun container-paths-of (description)
  "The paths of the descriptions under DESCRIPTION, its own included, that
hold their children as a plain sequence: the root, lists and vectors."
  (let ((paths '()))
    (labels ((walk (node path)
               (when (member (first node) '(:source :list :vector))
                 (push path paths))
               (loop for child in (third node)
                     for index from 0
                     do (walk child (append path (list index))))))
      (walk description '()))
    (nreverse paths)))

(defun with-before (node before)
  "The description NODE with the trivia BEFORE."
  (list* (first node) (second node) (third node) before (nthcdr 4 node)))

(defun spaced (node)
  "NODE, a description, with its trivia before it starting with white space
and without a byte order mark."
  (let ((before (remove :byte-order-mark (fourth node) :key #'first)))
    (with-before node (if (eq (first (first before)) :whitespace)
                          before
                          (cons (list :whitespace " ") before)))))

(defun insert-child (rng description path node)
  "DESCRIPTION with NODE put among the children of the description at PATH,
before the opaque child if there is one, kept apart from its neighbours."
  (let* ((container (description-at description path))
         (children (third container))
         (limit (or (position :opaque children :key #'first) (length children)))
         (index (rng-below rng (1+ limit))))
    (when (and (zerop index) children
               (find :byte-order-mark (fourth (first children)) :key #'first))
      (setf index (min 1 limit)))
    (let ((placed (if (zerop index)
                      (with-before node (remove :byte-order-mark (fourth node) :key #'first))
                      (spaced node))))
      (setf description
            (with-children description path
                           (lambda (children)
                             (append (subseq children 0 index)
                                     (list placed)
                                     (let ((rest (nthcdr index children)))
                                       (if rest
                                           (cons (spaced (first rest)) (rest rest))
                                           rest))))))
      ;; Nothing may run on from the new last child into the trivia that
      ;; closes its parent.
      (let ((end (sixth (description-at description path))))
        (if (and (= index (length children)) end (not (eq (first (first end)) :whitespace)))
            (update-at description path
                       (lambda (node)
                         (append (subseq node 0 5) (list (cons (list :whitespace " ") end)))))
            description)))))

(defun mutate (rng description standard)
  "DESCRIPTION changed by one random edit: a child deleted, inserted,
moved or replaced, or the trivia before a child changed."
  (let* ((paths (container-paths-of description))
         (path (nth (rng-below rng (length paths)) paths))
         (children (third (description-at description path)))
         (count (length children))
         (index (and (plusp count) (rng-below rng count)))
         (child (and index (nth index children))))
    (flet ((without (description)
             (with-children description path
                            (lambda (children)
                              (append (subseq children 0 index) (nthcdr (1+ index) children))))))
      (case (if child (rng-below rng 5) 1)
        (0 (without description))
        (1 (insert-child rng description path
                         (random-node rng (1+ (rng-below rng 6)) '() standard)))
        (2 (if (eq (first child) :opaque)
               description
               (let* ((rest (without description))
                      (paths (container-paths-of rest)))
                 (insert-child rng rest (nth (rng-below rng (length paths)) paths) child))))
        (3 (with-children description path
                          (lambda (children)
                            (loop for c in children
                                  for i from 0
                                  collect (if (= i index)
                                              (random-node rng (1+ (rng-below rng 6)) (fourth child)
                                                           standard)
                                              c)))))
        (t (if (eq (first child) :opaque)
               description
               (with-children description path
                              (lambda (children)
                                (loop for c in children
                                      for i from 0
                                      collect (if (= i index)
                                                  (with-before
                                                   c (append (remove :byte-order-mark (fourth c)
                                                                     :key #'first :test-not #'eq)
                                                             (random-trivia rng :space (if (zerop i) :or-empty t)
                                                                                :standard standard)))
                                                  c))))))))))

(defun random-source-pair (rng size &key standard)
  "Two descriptions of source, as RANDOM-SOURCE makes them: a random one of
at most SIZE nodes, and the same after up to four random edits, each a
child deleted, inserted, moved or replaced, or the trivia before a child
changed.  The texts SOURCE-TEXT prints from the two are a base and a
target for the source diff."
  (let* ((base (random-source rng size :standard standard))
         (target base))
    (dotimes (i (rng-below rng 5))
      (setf target (mutate rng target standard)))
    (values base target)))

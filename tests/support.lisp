;;;; tests/support.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Small things the tests share.

(in-package #:cl-structural-diff/tests)

(defun summary (results)
  "For each of RESULTS, a list of its group, its description and whether it
passed."
  (mapcar (lambda (result)
            (list (result-group result) (result-description result) (result-passed-p result)))
          results))

(defun ends-with-p (text suffix)
  "True if the string TEXT ends with the string SUFFIX."
  (eql (search suffix text :from-end t)
       (- (length text) (length suffix))))

(define-condition probe-error (error)
  ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (write-string "boom" stream)))
  (:documentation "An error the tests signal on purpose."))

(define-condition probe-serious (serious-condition)
  ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (write-string "out of something" stream)))
  (:documentation "A serious condition that is not an error, signalled on purpose."))

(define-condition probe-note (condition)
  ()
  (:documentation "A condition that is not serious, signalled on purpose."))

;;; For the tests of the tree model.

(defun kinds-of (nodes)
  "The kind of each of NODES, a sequence of nodes, as a list."
  (map 'list #'node-kind nodes))

(defun labels-of (nodes)
  "The label of each of NODES, a sequence of nodes, as a list."
  (map 'list #'node-label nodes))

(defun hashes-of (objects)
  "The hash of the tree NODE-FROM-OBJECT makes of each of OBJECTS, a list."
  (mapcar (lambda (object) (node-hash (node-from-object object))) objects))

(defun code-units (code-points limit)
  "The character codes that hold CODE-POINTS, a list, on an implementation
whose character codes are below LIMIT: the code point itself where it is
below LIMIT, and the two surrogates of UTF-16 where it is not."
  (let ((codes '()))
    (dolist (code-point code-points (nreverse codes))
      (if (< code-point limit)
          (push code-point codes)
          (let ((offset (- code-point #x10000)))
            (push (+ #xD800 (ash offset -10)) codes)
            (push (+ #xDC00 (logand offset #x3FF)) codes))))))

(defun string-of-code-points (&rest code-points)
  "A string that holds CODE-POINTS the way this implementation holds them:
one character each where it has a character for the code point, and the
two surrogates of UTF-16 where its characters stop at #xFFFF.  No code
point may be a surrogate or a noncharacter."
  (map '(vector character) #'code-char (code-units code-points char-code-limit)))

(defun string-of-codes (&rest codes)
  "A string of one character for each of CODES, or NIL when this
implementation has no character for one of them.  Some implementations
have no characters whose codes are surrogates, and so no such strings."
  (let ((characters (mapcar (lambda (code)
                              (and (< code char-code-limit) (code-char code)))
                            codes)))
    (and (every #'characterp characters)
         (coerce characters '(vector character)))))

(defun mixed (hash code-points)
  "HASH combined, with MIX, with the number of CODE-POINTS and then with
each of them: what MIX-STRING is to give for a string that holds them."
  (reduce #'mix code-points :initial-value (mix hash (length code-points))))

(defun all-different-p (items)
  "True if no two of ITEMS, a list, are EQL."
  (= (length items) (length (remove-duplicates items))))

(defun circular-p (object)
  "True if NODE-FROM-OBJECT refuses OBJECT as circular."
  (signals-p 'circular-structure-error (lambda () (node-from-object object))))

(defclass colliding-node (node)
  ()
  (:documentation "A node whose hash is always 0, so that two of them have the same hash
whatever they hold.  It stands in for a collision of the real hash."))

(defmethod node-hash ((node colliding-node))
  0)

(defun collide (node)
  "NODE, made into a node whose hash is 0."
  (change-class node 'colliding-node))

(defclass probe-point ()
  ((x :initarg :x :reader probe-x)
   (y :initarg :y :reader probe-y))
  (:documentation "A class the tests open up, with a list of two parts."))

(defmethod object-parts ((object probe-point))
  (values (list (probe-x object) (probe-y object)) t))

(defclass probe-bag ()
  ((items :initarg :items :accessor probe-items))
  (:documentation "A class the tests open up, with a vector of any number of parts."))

(defmethod object-parts ((object probe-bag))
  (values (probe-items object) t))

(defclass probe-closed ()
  ()
  (:documentation "A class the tests leave closed: its instances are leaves."))

;;; For the tests of matching, edit scripts and rendering.

(defun tree (object)
  "The tree of nodes NODE-FROM-OBJECT makes of OBJECT."
  (node-from-object object))

(defun brief (script)
  "The edits of SCRIPT in short: for each, its kind, its path, its place,
the object its tree stands for and its shape, with an insert that a move
lands in written as its position among the edits."
  (let ((edits (script-edits script)))
    (mapcar (lambda (edit)
              (let ((place (edit-place edit)))
                (list (edit-kind edit)
                      (edit-path edit)
                      (if (eq (first place) :in)
                          (list* :in (position (second place) edits) (cddr place))
                          place)
                      (and (edit-tree edit) (object-from-node (edit-tree edit)))
                      (edit-shape edit))))
            edits)))

(defun diff-brief (base target &rest keys)
  "The edits of the diff of the objects BASE and TARGET in short: see
BRIEF.  KEYS go to DIFF."
  (brief (apply #'diff (tree base) (tree target) keys)))

(defun regions-of (script)
  "The base path and the target path of each equal region of SCRIPT."
  (mapcar (lambda (region)
            (list (region-base-path region) (region-target-path region)))
          (script-regions script)))

(defun hand-script (&rest edits)
  "An edit script read from EDITS, each (kind path place tree shape) as
SCRIPT-TO-SEXP prints an edit but with TREE an object, given to
NODE-FROM-OBJECT, and with no provenance.  A place (:in k ...) names the
K-th of EDITS."
  (sexp-to-script
   (list :edit-script
         (mapcar (lambda (edit)
                   (destructuring-bind (kind path place object &optional shape) edit
                     (list kind path place
                           (and (member kind '(:insert :replace)) (node-to-sexp (tree object)))
                           shape
                           '(:provenance nil :node 1 nil))))
                 edits)
         '())))

(defun applied (base script)
  "The object APPLY-EDITS makes of the object BASE with SCRIPT."
  (object-from-node (apply-edits (tree base) script)))

(defun edit-error-reason-of (function)
  "The reason of the EDIT-ERROR FUNCTION signals, or NIL if it signals
none."
  (handler-case (progn (funcall function) nil)
    (edit-error (condition) (edit-error-reason condition))))

(defun type-error-datum-of (function)
  "The datum of the STRUCTURAL-DIFF-TYPE-ERROR FUNCTION signals, or :NONE
if it signals none."
  (handler-case (progn (funcall function) :none)
    (structural-diff-type-error (condition) (type-error-datum condition))))

(defun collide-all (node)
  "NODE and every node under it made into nodes whose hash is 0."
  (loop for child across (node-children node)
        do (collide-all child))
  (collide node))

(defun without-floats (tree)
  "TREE, from RANDOM-TREE, with every float in it put to the symbol
FLOAT, so that what is printed of it is the same on every
implementation."
  (cond ((floatp tree) 'float)
        ((consp tree) (cons (without-floats (car tree)) (without-floats (cdr tree))))
        ((and (vectorp tree) (not (stringp tree))) (map 'vector #'without-floats tree))
        (t tree)))

(defun marker-tree (base script &rest keys)
  "The tree of the marker tree of SCRIPT on BASE, without its head."
  (getf (rest (apply #'render-markers base script keys)) :tree))

(defun printed (object)
  "OBJECT printed as a string, as the tests print marker trees."
  (with-standard-io-syntax
    (let ((*print-readably* nil)
          (*package* (find-package '#:cl-structural-diff/tests)))
      (prin1-to-string object))))

(defun rendered (base script)
  "The marker tree of SCRIPT on the object BASE, without its head, printed
as a string."
  (printed (marker-tree (tree base) script)))

(defun node-at (node path)
  "The node under NODE at PATH."
  (dolist (index path node)
    (setf node (aref (node-children node) index))))

(defun strictly-under-p (above path)
  "True if the path PATH is below the path ABOVE, and not ABOVE itself."
  (and (< (length above) (length path))
       (equal above (subseq path 0 (length above)))))

(defun script-cost (base script)
  "The cost of SCRIPT on the tree BASE in the units of TREE-EDIT-DISTANCE,
with a move at 1: an insert costs the nodes it brings in, a replace the
nodes of the old subtree and of the new one less one (the root is renamed
and the rest deleted and inserted), a delete the nodes it takes away, which
are those that no move carries out, and a move 1."
  (let* ((edits (script-edits script))
         (sources (loop for edit in edits
                        when (eq (edit-kind edit) :move)
                          collect (edit-path edit))))
    (loop for edit in edits
          sum (ecase (edit-kind edit)
                (:insert (node-size (edit-tree edit)))
                (:replace (+ (node-size (node-at base (edit-path edit)))
                             (node-size (edit-tree edit))
                             -1))
                (:move 1)
                (:delete
                 (let* ((path (edit-path edit))
                        (inside (remove-if-not (lambda (source) (strictly-under-p path source))
                                               sources))
                        (outermost (remove-if (lambda (source)
                                                (some (lambda (other) (strictly-under-p other source))
                                                      inside))
                                              inside)))
                   (- (node-size (node-at base path))
                      (loop for source in outermost
                            sum (node-size (node-at base source))))))))))

(defun render-body (base script &rest keys)
  "The text view of SCRIPT on the source BASE, with KEYS, without its first
line, which names the definition and the level."
  (let ((text (apply #'render-source-diff base script keys)))
    (subseq text (1+ (position #\Newline text)))))

(defun listed-changes (base script &rest keys)
  "The changes SOURCE-CHANGES lists for SCRIPT on the source BASE, with
KEYS, without their records."
  (mapcar (lambda (entry)
            (list :kind (getf entry :kind) :base (getf entry :base) :target (getf entry :target)
                  :group (getf entry :group) :level (getf entry :level)))
          (apply #'source-changes base script keys)))

;;; Line ends.  A Lisp writes a file of text with its system's line ends:
;;; LispWorks on Windows writes CR LF where SBCL writes LF.  A test
;;; that reads such a file back, or compares output with a fixture, reads
;;; the two alike.

(defun lf-line-ends (text)
  "TEXT with every CR LF, and every CR alone, read as one LF."
  (with-output-to-string (out nil :element-type 'character)
    (do ((index 0 (1+ index)))
        ((>= index (length text)))
      (let ((char (char text index)))
        (cond ((char/= char #\Return)
               (write-char char out))
              (t
               (write-char #\Linefeed out)
               (when (and (< (1+ index) (length text))
                          (char= (char text (1+ index)) #\Linefeed))
                 (incf index))))))))

(defun same-text-p (one other)
  "True when the texts ONE and OTHER are the same once every CR LF, and
every CR alone, is read as one LF."
  (string= (lf-line-ends one) (lf-line-ends other)))

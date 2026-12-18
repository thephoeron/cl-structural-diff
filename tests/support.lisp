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
  (map 'string #'code-char (code-units code-points char-code-limit)))

(defun string-of-codes (&rest codes)
  "A string of one character for each of CODES, or NIL when this
implementation has no character for one of them.  Some implementations
have no characters whose codes are surrogates, and so no such strings."
  (let ((characters (mapcar (lambda (code)
                              (and (< code char-code-limit) (code-char code)))
                            codes)))
    (and (every #'characterp characters)
         (coerce characters 'string))))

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

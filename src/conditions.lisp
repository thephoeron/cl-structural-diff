;;;; src/conditions.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The condition hierarchy.  Every condition cl-structural-diff signals
;;;; is a STRUCTURAL-DIFF-CONDITION, so a caller can handle all of the
;;;; library's conditions at once.  An error means the call can't go on as
;;;; asked.  DIFF-FALLBACK (a working name) is not an error and not a
;;;; warning: it tells a caller that a result was reached by a more
;;;; primitive comparison than the one asked for.  Signalled with SIGNAL,
;;;; it does nothing unless a handler is listening.  MERGE-CONFLICT is not
;;;; an error either: a merge signals it for each conflict, and a handler
;;;; may resolve the conflict with a restart.
;;;;
;;;;   structural-diff-condition
;;;;     structural-diff-error
;;;;       structural-diff-type-error  (a TYPE-ERROR too)
;;;;       circular-structure-error
;;;;       edit-error
;;;;       source-encoding-error
;;;;     diff-fallback
;;;;     merge-conflict

(in-package #:cl-structural-diff/conditions)

(define-condition structural-diff-condition (condition)
  ()
  (:documentation "The root of every condition cl-structural-diff signals."))

(define-condition structural-diff-error (structural-diff-condition error)
  ()
  (:documentation "The root of the errors cl-structural-diff signals: the call can't go
on as asked."))

(define-condition structural-diff-type-error (structural-diff-error type-error)
  ()
  (:documentation "Signalled when an argument to a function of the library is not of the
type the function needs.  It is a TYPE-ERROR too, so TYPE-ERROR-DATUM gives
the argument and TYPE-ERROR-EXPECTED-TYPE the type it should have had."))

(define-condition circular-structure-error (structural-diff-error)
  ((object :initarg :object :initform nil :reader circular-structure-error-object
           :documentation "The cons, vector or opened object that was reached again from
inside itself."))
  (:report (lambda (condition stream)
             (declare (ignore condition))
             ;; The object is left out of the report: printing a circular
             ;; object does not end unless *PRINT-CIRCLE* is true.
             (write-string "The object contains itself, and a circular structure can't be made into a tree."
                           stream)))
  (:documentation "Signalled when an object that is to be made into a tree contains
itself.  A tree can't hold a circular structure, so it is out of scope.
An object that is only shared, reached twice and never from inside itself,
is not an error."))

(define-condition edit-error (structural-diff-error)
  ((edit :initarg :edit :initform nil :reader edit-error-edit
         :documentation "The edit that doesn't fit, or the part of a printed script that
is malformed.")
   (reason :initarg :reason :initform nil :reader edit-error-reason
           :documentation "Why, as a keyword: :MALFORMED, :NO-SUCH-NODE, :OUT-OF-RANGE,
:TWICE, :ROOT, :INSIDE-REMOVED or :CYCLE."))
  (:report (lambda (condition stream)
             ;; The edit is left out of the report: it can hold a whole tree.
             (format stream "An edit doesn't fit the tree or is malformed: ~(~A~)."
                     (edit-error-reason condition))))
  (:documentation "Signalled when an edit script doesn't fit the tree it is applied to,
and when a printed edit script is malformed.  The reason says what is
wrong:

  :malformed       the edit, or the printed form, is not of the right shape
  :no-such-node    a path leads to no node
  :out-of-range    a gap is past the last child
  :twice           two edits act on one node, or one edit is there twice
  :root            an edit other than a replace acts on the root
  :inside-removed  an edit acts on, or lands at, what another deletes or
                   replaces
  :cycle           a move lands inside the node it moves"))

(define-condition diff-fallback (structural-diff-condition)
  ((reason :initarg :reason :initform nil :reader diff-fallback-reason
           :documentation "Why the comparison asked for was given up, or NIL when it
isn't known.")
   (from :initarg :from :initform nil :reader diff-fallback-from
         :documentation "The comparison that was given up, or NIL when it isn't known.")
   (to :initarg :to :initform nil :reader diff-fallback-to
       :documentation "The more primitive comparison used in its place, or NIL when it
isn't known."))
  (:report (lambda (condition stream)
             (format stream "Fell back from ~S to ~S because of ~S."
                     (diff-fallback-from condition)
                     (diff-fallback-to condition)
                     (diff-fallback-reason condition))))
  (:documentation "Signalled when part of a result was reached by a more primitive
comparison than the one asked for.  It is not an error and not a warning:
signalled with SIGNAL, it returns unless a handler transfers control."))

(define-condition source-encoding-error (structural-diff-error)
  ((offset :initarg :offset :initform nil :reader source-encoding-error-offset
           :documentation "The offset, in octets from the start of the file, of the first
octet that does not start a well-formed UTF-8 sequence."))
  (:report (lambda (condition stream)
             (format stream "The source is not well-formed UTF-8 at octet ~D."
                     (source-encoding-error-offset condition))))
  (:documentation "Signalled when a file of source is not well-formed UTF-8, the encoding
the source front end reads.  The offset says where, in octets."))

(define-condition merge-conflict (structural-diff-condition)
  ((conflict :initarg :conflict :initform nil :reader merge-conflict-conflict
             :documentation "The conflict: a CONFLICT, which says its kind and the edits of
each side."))
  (:report (lambda (condition stream)
             (declare (ignore condition))
             ;; The edits are left out of the report: they can hold whole trees.
             (write-string "The two sides of a merge conflict." stream)))
  (:documentation "Signalled by a merge for each conflict between the two sides.  It is
not an error: signalled with SIGNAL, it returns unless a handler transfers
control, and the conflict is then kept.  A handler may resolve it with the
restarts TAKE-OURS, TAKE-THEIRS, TAKE-BASE and, for a conflict of kind
:SAME-GAP, TAKE-BOTH."))

;;; The readers of the conditions' slots, with the documentation of their
;;; slots.
(setf (documentation 'circular-structure-error-object 'function)
      "The cons, vector or opened object that was reached again from inside
itself, of a CIRCULAR-STRUCTURE-ERROR."
      (documentation 'edit-error-edit 'function)
      "The edit that doesn't fit, or the part of a printed script that is
malformed, of an EDIT-ERROR."
      (documentation 'edit-error-reason 'function)
      "Why an EDIT-ERROR was signalled, as a keyword: :MALFORMED,
:NO-SUCH-NODE, :OUT-OF-RANGE, :TWICE, :ROOT, :INSIDE-REMOVED or :CYCLE."
      (documentation 'diff-fallback-reason 'function)
      "Why the comparison asked for was given up, of a DIFF-FALLBACK, or NIL
when it isn't known."
      (documentation 'diff-fallback-from 'function)
      "The comparison a DIFF-FALLBACK gave up, or NIL when it isn't known."
      (documentation 'diff-fallback-to 'function)
      "The more primitive comparison a DIFF-FALLBACK used in its place, or NIL
when it isn't known."
      (documentation 'source-encoding-error-offset 'function)
      "The offset, in octets from the start of the file, of the first octet
that does not start a well-formed UTF-8 sequence, of a
SOURCE-ENCODING-ERROR."
      (documentation 'merge-conflict-conflict 'function)
      "The CONFLICT a MERGE-CONFLICT was signalled for.")

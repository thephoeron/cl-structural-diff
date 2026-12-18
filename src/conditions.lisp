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
;;;; it does nothing unless a handler is listening.
;;;;
;;;;   structural-diff-condition
;;;;     structural-diff-error
;;;;     diff-fallback

(in-package #:cl-structural-diff/conditions)

(define-condition structural-diff-condition (condition)
  ()
  (:documentation "The root of every condition cl-structural-diff signals."))

(define-condition structural-diff-error (structural-diff-condition error)
  ()
  (:documentation "The root of the errors cl-structural-diff signals: the call can't go
on as asked."))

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
signalled with SIGNAL, it returns unless a handler transfers control.
DIFF-FALLBACK is a working name, and its slots may change before 0.1.0."))

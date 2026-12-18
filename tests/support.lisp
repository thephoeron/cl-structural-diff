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

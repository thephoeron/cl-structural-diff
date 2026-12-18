;;;; tests/conditions.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

(in-package #:cl-structural-diff/tests)

(define-group conditions
  (check "structural-diff-condition is a condition and not an error"
         (equal (list (subtypep 'structural-diff-condition 'condition)
                      (subtypep 'structural-diff-condition 'error)
                      (subtypep 'structural-diff-condition 'warning))
                '(t nil nil)))
  (check "structural-diff-error is an error under the root"
         (equal (list (subtypep 'structural-diff-error 'structural-diff-condition)
                      (subtypep 'structural-diff-error 'error))
                '(t t)))
  (check "diff-fallback is under the root and is not an error, a warning or serious"
         (equal (list (subtypep 'diff-fallback 'structural-diff-condition)
                      (subtypep 'diff-fallback 'structural-diff-error)
                      (subtypep 'diff-fallback 'error)
                      (subtypep 'diff-fallback 'warning)
                      (subtypep 'diff-fallback 'serious-condition))
                '(t nil nil nil nil)))
  (check "structural-diff-error can be signalled, and a handler for the root sees it"
         (equal (list (signals-p 'error (lambda () (signal 'structural-diff-error)))
                      (signals-p 'structural-diff-condition
                                 (lambda () (error 'structural-diff-error))))
                '(t t)))
  (check "diff-fallback reaches a handler, and SIGNAL returns when there is none"
         (equal (list (signals-p 'diff-fallback (lambda () (signal 'diff-fallback)))
                      (signals-p 'structural-diff-condition (lambda () (signal 'diff-fallback)))
                      (signals-p 'error (lambda () (signal 'diff-fallback)))
                      (signal 'diff-fallback))
                '(t t nil nil)))
  (check "diff-fallback carries the reason and the two kinds of diff"
         (let ((condition (make-condition 'diff-fallback
                                          :reason :over-budget :from :structural :to :lines)))
           (equal (list (diff-fallback-reason condition)
                        (diff-fallback-from condition)
                        (diff-fallback-to condition))
                  '(:over-budget :structural :lines))))
  (check "the slots of diff-fallback default to NIL"
         (let ((condition (make-condition 'diff-fallback)))
           (equal (list (diff-fallback-reason condition)
                        (diff-fallback-from condition)
                        (diff-fallback-to condition))
                  '(nil nil nil))))
  (check "diff-fallback reports what fell back, to what, and why"
         (equal (with-standard-io-syntax
                  (princ-to-string (make-condition 'diff-fallback :reason :over-budget
                                                                  :from :structural :to :lines)))
                "Fell back from :STRUCTURAL to :LINES because of :OVER-BUDGET.")))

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
                "Fell back from :STRUCTURAL to :LINES because of :OVER-BUDGET."))
  (check "structural-diff-type-error is the library's error and a type-error"
         (equal (list (subtypep 'structural-diff-type-error 'structural-diff-error)
                      (subtypep 'structural-diff-type-error 'type-error)
                      (signals-p 'type-error
                                 (lambda ()
                                   (error 'structural-diff-type-error :datum 1 :expected-type 'symbol))))
                '(t t t)))
  (check "structural-diff-type-error carries the datum and the type expected"
         (let ((condition (make-condition 'structural-diff-type-error
                                          :datum "seven" :expected-type 'symbol)))
           (equal (list (type-error-datum condition) (type-error-expected-type condition))
                  '("seven" symbol))))
  (check "circular-structure-error is an error under the root"
         (equal (list (subtypep 'circular-structure-error 'structural-diff-error)
                      (subtypep 'circular-structure-error 'type-error)
                      (signals-p 'structural-diff-condition
                                 (lambda () (error 'circular-structure-error))))
                '(t nil t)))
  (check "circular-structure-error carries the object, which defaults to NIL"
         (equal (list (circular-structure-error-object
                       (make-condition 'circular-structure-error :object 'ring))
                      (circular-structure-error-object
                       (make-condition 'circular-structure-error)))
                '(ring nil)))
  ;; The object is circular, so the report must not try to print it.
  (check "circular-structure-error reports without printing the object"
         (let ((ring (list 1 2)))
           (setf (cdr (last ring)) ring)
           (equal (princ-to-string (make-condition 'circular-structure-error :object ring))
                  "The object contains itself, and a circular structure can't be made into a tree.")))
  (check "edit-error is an error under the root and not a type-error"
         (equal (list (subtypep 'edit-error 'structural-diff-error)
                      (subtypep 'edit-error 'type-error)
                      (signals-p 'structural-diff-condition (lambda () (error 'edit-error))))
                '(t nil t)))
  (check "edit-error carries the edit and the reason, which default to NIL"
         (let ((condition (make-condition 'edit-error :edit '(:delete (0)) :reason :root)))
           (equal (list (edit-error-edit condition) (edit-error-reason condition)
                        (edit-error-edit (make-condition 'edit-error))
                        (edit-error-reason (make-condition 'edit-error)))
                  '((:delete (0)) :root nil nil))))
  (check "edit-error reports the reason and not the edit"
         (equal (princ-to-string (make-condition 'edit-error :edit (list "a long tree")
                                                             :reason :inside-removed))
                "An edit doesn't fit the tree or is malformed: inside-removed."))
  (check "source-encoding-error is an error under the root and not a type-error"
         (equal (list (subtypep 'source-encoding-error 'structural-diff-error)
                      (subtypep 'source-encoding-error 'type-error)
                      (signals-p 'structural-diff-condition (lambda () (error 'source-encoding-error))))
                '(t nil t)))
  (check "source-encoding-error carries the offset, which defaults to NIL, and reports it"
         (equal (list (source-encoding-error-offset (make-condition 'source-encoding-error :offset 12))
                      (source-encoding-error-offset (make-condition 'source-encoding-error))
                      (princ-to-string (make-condition 'source-encoding-error :offset 12)))
                '(12 nil "The source is not well-formed UTF-8 at octet 12."))))

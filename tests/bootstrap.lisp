;;;; tests/bootstrap.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The other half of the harness's tests of itself.  The self-tests in
;;;; tests/self-tests.lisp test the harness and are judged by a few lines
;;;; of their own.  This group tests those few lines, and it is judged by
;;;; the harness.

(in-package #:cl-structural-diff/tests)

(define-group bootstrap
  (check "a self-test passes when its body returns true and fails when it returns false"
         (equal (summary (list (self-test-result "s" (lambda () 5) '(5))
                               (self-test-result "t" (lambda () nil) '(nil))))
                '((:self-test "s" t) (:self-test "t" nil))))
  (check "a self-test's result keeps its body and has no detail when nothing went wrong"
         (let ((result (self-test-result "s" (lambda () t) '((some body)))))
           (equal (list (result-form result) (result-detail result) (result-trials result))
                  '(((some body)) () ()))))
  (check "an error in a self-test is a failure that says what was signalled"
         (let ((result (self-test-result "s" (lambda () (error 'probe-error)) '())))
           (equal (list (result-passed-p result) (result-detail result))
                  '(nil ("an error escaped the self-test" "probe-error: boom")))))
  (check "a serious condition that is not an error fails a self-test too"
         (let ((result (self-test-result "s" (lambda () (error 'probe-serious)) '())))
           (equal (list (result-passed-p result) (result-detail result))
                  '(nil ("an error escaped the self-test" "probe-serious: out of something")))))
  (check "run-self-tests judges each self-test, in order"
         (equal (summary (run-self-tests (list (list "s" (lambda () t) '())
                                               (list "t" (lambda () nil) '())
                                               (list "u" (lambda () (error 'probe-error)) '()))))
                '((:self-test "s" t) (:self-test "t" nil) (:self-test "u" nil))))
  (check "run-self-tests runs the registered self-tests when it is given none"
         (let ((*self-tests* (list (list "s" (lambda () t) '()))))
           (equal (summary (run-self-tests))
                  '((:self-test "s" t)))))
  (check "define-self-test keeps the order, replaces in place and returns the name"
         (let ((*self-tests* '())
               (returned '()))
           (push (define-self-test "one" t) returned)
           (push (define-self-test "two" t) returned)
           (push (define-self-test "one" nil) returned)
           (equal (list returned
                        (mapcar #'first *self-tests*)
                        (mapcar #'third *self-tests*)
                        (summary (run-self-tests)))
                  '(("one" "two" "one")
                    ("one" "two")
                    ((nil) (t))
                    ((:self-test "one" nil) (:self-test "two" t)))))))

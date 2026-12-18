;;;; tests/harness/package.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The package of the test harness.  It uses CL and nothing else: it does
;;;; not use the library it helps to test, so a bug in the library can't
;;;; bend the tool that judges it.

(in-package #:cl-user)

(defpackage #:cl-structural-diff/harness
  (:use #:cl)
  (:export
   ;; Random numbers.
   #:make-rng
   #:rng-next
   #:rng-below
   #:string-seed
   ;; Results.
   #:result-group
   #:result-description
   #:result-passed-p
   #:result-form
   #:result-detail
   #:result-trials
   ;; Checks.
   #:check
   #:check-none
   #:check-trials
   #:signals-p
   #:run-trial
   ;; Groups and self-tests.
   #:define-group
   #:define-self-test
   #:*groups*
   #:*self-tests*
   #:find-test
   #:call-as-group
   ;; Running and reporting.
   #:*seed*
   #:run-groups
   #:run-self-tests
   #:run-all
   #:run-all-or-fail
   #:tests-failed
   #:report
   #:all-passed-p
   #:exit-code
   ;; The table of exported symbols.
   #:external-symbols
   #:mentions-p
   #:export-problems))
(setf (documentation (find-package '#:cl-structural-diff/harness) t)
      "The test harness of cl-structural-diff, in plain ANSI Common Lisp:
named groups of checks, a random number generator in integer arithmetic,
seeded trials, plain reports and a check of the table of exported symbols.")

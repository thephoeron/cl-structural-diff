;;;; tests/tools/run-tests.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Load cl-structural-diff and its tests from this checkout and run them:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/run-tests.lisp
;;;;
;;;; and the like on the other Lisps.  It prints
;;;; CL-STRUCTURAL-DIFF-TESTS-PASSED and exits with status 0 only when every
;;;; check passed, and exits with status 1 on any failure or error.  Look
;;;; for the line as well as the status: a Lisp can end with status 0 after
;;;; an internal error.
;;;;
;;;; This script is the one place where UIOP is used, for the exit status,
;;;; which standard Common Lisp has no way to set.  The library and its
;;;; tests don't use it.

(unless (find-package "ASDF")
  (handler-case (require "asdf")
    (error () (require "ASDF"))))

;;; CHAR-CODE-LIMIT says whether characters stop at #xFFFF, which decides
;;; which branches of the source front end a run can take.
(format t "~&IMPLEMENTATION: ~A ~A, CHAR-CODE-LIMIT ~D~%"
        (lisp-implementation-type) (lisp-implementation-version) char-code-limit)

;;; The checkout is two directories above this file, wherever the Lisp was
;;; started from.
(push (make-pathname :name nil :type nil :version nil
                     :directory (butlast (pathname-directory *load-truename*) 2)
                     :defaults *load-truename*)
      asdf:*central-registry*)

(handler-case
    (progn
      (asdf:test-system "cl-structural-diff")
      (format t "~&CL-STRUCTURAL-DIFF-TESTS-PASSED~%")
      (finish-output)
      (uiop:quit 0))
  (serious-condition (condition)
    (finish-output)
    (format *error-output* "~&Test run failed: ~S: ~A~%" (type-of condition) condition)
    (finish-output *error-output*)
    (uiop:quit 1)))

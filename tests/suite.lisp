;;;; tests/suite.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

(in-package #:cl-structural-diff/tests)

(defun test-all (&key (seed *seed*) (stream *standard-output*))
  "Run the harness's self-tests and then every group, with SEED as the seed
of the trials, and print the report to STREAM.  Return true if everything
passed, and signal an error of type TESTS-FAILED if anything did not.  This
is what (asdf:test-system \"cl-structural-diff\") calls."
  (run-all-or-fail :seed seed :stream stream))

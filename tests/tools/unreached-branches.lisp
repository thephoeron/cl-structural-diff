;;;; tests/tools/unreached-branches.lisp

;;;; The branches the tests can't reach, each with its reason.  The coverage
;;;; script (tests/tools/coverage.lisp) reads this file as data.  It fails
;;;; when sb-cover reports a branch that is not fully taken and is not
;;;; listed here, and when an entry here no longer matches such a branch.
;;;;
;;;; The file holds one list.  Each entry is a list of three strings:
;;;;
;;;;   ("the file, from the top of the checkout"
;;;;    "the source line the branch starts on, without the spaces around it"
;;;;    "why no test can take the branch both ways")
;;;;
;;;; The list is empty: at milestone 1 every branch of the library, of the
;;;; harness and of the tests is taken both ways.

()

;;;; tests/packages.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

(in-package #:cl-structural-diff/tests)

(defparameter *layer-packages*
  '("CL-STRUCTURAL-DIFF/CONDITIONS"
    "CL-STRUCTURAL-DIFF/NODES"
    "CL-STRUCTURAL-DIFF/MATCHING"
    "CL-STRUCTURAL-DIFF/EDITS"
    "CL-STRUCTURAL-DIFF/IN-MEMORY")
  "The names of the packages of the library's layers.")

(defparameter *front-end-packages*
  '("CL-STRUCTURAL-DIFF/IN-MEMORY")
  "The names of the packages of the library's front ends: the layers that
make trees of something.  The other layers are the core.")

(defparameter *library-packages*
  (append *layer-packages* '("CL-STRUCTURAL-DIFF"))
  "The names of every package of the library.")

(defun layer-symbols ()
  "Every external symbol of the layers' packages."
  (loop for name in *layer-packages*
        append (external-symbols name)))

(define-group packages
  (check-none "every package of the library exists"
              (remove-if #'find-package *library-packages*))
  (check-none "the top-level package exports every symbol the layers export"
              (remove-if (lambda (symbol)
                           (eq :external
                               (nth-value 1 (find-symbol (symbol-name symbol)
                                                         "CL-STRUCTURAL-DIFF"))))
                         (layer-symbols)))
  (check-none "the top-level package's symbols are the layers' own symbols"
              (remove-if (lambda (symbol)
                           (eq symbol (find-symbol (symbol-name symbol) "CL-STRUCTURAL-DIFF")))
                         (layer-symbols)))
  (check-none "the top-level package exports nothing of its own"
              (set-difference (external-symbols "CL-STRUCTURAL-DIFF") (layer-symbols)))
  (check-none "every package of the library uses only COMMON-LISP and the library"
              (loop for name in *library-packages*
                    append (set-difference
                            (mapcar #'package-name (package-use-list name))
                            (cons "COMMON-LISP" *library-packages*)
                            :test #'string=)))
  (check-none "no package of the core uses a front end"
              (loop for name in (set-difference *layer-packages* *front-end-packages*
                                                :test #'string=)
                    append (intersection (mapcar #'package-name (package-use-list name))
                                         *front-end-packages*
                                         :test #'string=)))
  (check-none "every package of the library says what it is for"
              (remove-if (lambda (name)
                           (stringp (documentation (find-package name) t)))
                         *library-packages*)))

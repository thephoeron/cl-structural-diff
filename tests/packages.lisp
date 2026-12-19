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
    "CL-STRUCTURAL-DIFF/IN-MEMORY"
    "CL-STRUCTURAL-DIFF/SOURCE"
    "CL-STRUCTURAL-DIFF/SOURCE-DIFF"
    "CL-STRUCTURAL-DIFF/RENDERING"
    "CL-STRUCTURAL-DIFF/MERGE"
    "CL-STRUCTURAL-DIFF/GIT")
  "The names of the packages of the library's layers.")

(defparameter *front-end-packages*
  '("CL-STRUCTURAL-DIFF/IN-MEMORY" "CL-STRUCTURAL-DIFF/SOURCE")
  "The names of the packages of the library's front ends: the layers that
make trees of something.")

(defparameter *output-packages*
  '("CL-STRUCTURAL-DIFF/SOURCE-DIFF" "CL-STRUCTURAL-DIFF/RENDERING" "CL-STRUCTURAL-DIFF/MERGE"
    "CL-STRUCTURAL-DIFF/GIT")
  "The names of the packages that show or merge diffs.  They build on the
front ends, so they are not part of the core.")

(defparameter *core-packages*
  (set-difference *layer-packages* (append *front-end-packages* *output-packages*)
                  :test #'string=)
  "The names of the packages of the core: the layers that are neither front
ends nor outputs.")

(defparameter *library-packages*
  (append *layer-packages* '("CL-STRUCTURAL-DIFF"))
  "The names of every package of the library.")

;;; Some Lisps, ECL and CLISP among them, keep no documentation for the
;;; reader of a structure's slot (CLHS DOCUMENTATION lets them).  This
;;; structure's reader is given some, and the check below asks for the
;;; documentation of a function only where the reader kept it.
(defstruct (documentation-probe (:constructor make-documentation-probe ())
                                (:copier nil) (:predicate nil))
  slot)

(setf (documentation 'documentation-probe-slot 'function) "A probe.")

(defun readers-keep-documentation-p ()
  "True when this Lisp keeps the documentation given to a structure's
reader."
  (stringp (documentation 'documentation-probe-slot 'function)))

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
              (loop for name in *core-packages*
                    append (intersection (mapcar #'package-name (package-use-list name))
                                         *front-end-packages*
                                         :test #'string=)))
  (check-none "no package of the core has a symbol of a front end or an output"
              (let ((outside (mapcar #'find-package
                                     (append *front-end-packages* *output-packages*)))
                    (symbols '()))
                (dolist (name *core-packages*)
                  (do-symbols (symbol name)
                    (push symbol symbols)))
                (remove-duplicates
                 (remove-if-not (lambda (symbol) (member (symbol-package symbol) outside))
                                symbols))))
  (check-none "every package of the library says what it is for"
              (remove-if (lambda (name)
                           (stringp (documentation (find-package name) t)))
                         *library-packages*))
  (check-none "every symbol the library exports has documentation"
              ;; A function, a macro, a variable, a class, a condition type
              ;; or a structure: each has its own kind of documentation.
              (remove-if (lambda (symbol)
                           (or (some (lambda (kind) (stringp (documentation symbol kind)))
                                     '(function variable type structure))
                               (and (fboundp symbol) (not (readers-keep-documentation-p)))))
                         (external-symbols "CL-STRUCTURAL-DIFF"))))

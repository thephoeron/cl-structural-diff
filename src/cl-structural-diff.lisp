;;;; src/cl-structural-diff.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The top-level package exports every symbol the conditions package,
;;;; the layer packages and the front ends export.  It uses all of them, so
;;;; each such symbol is accessible there by inheritance, and EXPORT
;;;; imports it first (CLHS, function EXPORT).  Two layers exporting
;;;; different symbols of the same name would already have made the
;;;; DEFPACKAGE of CL-STRUCTURAL-DIFF signal a name conflict.

(in-package #:cl-structural-diff)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (dolist (name '(#:cl-structural-diff/conditions
                  #:cl-structural-diff/nodes
                  #:cl-structural-diff/matching
                  #:cl-structural-diff/edits
                  #:cl-structural-diff/in-memory
                  #:cl-structural-diff/source
                  #:cl-structural-diff/source-diff
                  #:cl-structural-diff/rendering
                  #:cl-structural-diff/merge
                  #:cl-structural-diff/git))
    (do-external-symbols (symbol (find-package name))
      (export (list symbol) '#:cl-structural-diff))))

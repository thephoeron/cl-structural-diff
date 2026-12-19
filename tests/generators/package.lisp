;;;; tests/generators/package.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The package of the generators: random trees and random edits to them,
;;;; for the seeded trials.  It uses CL and the harness's random number
;;;; generator and nothing else.  Like the harness, it does not use the
;;;; library it helps to test: its trees are plain s-expressions, and it has
;;;; its own idea of what the children of one are and of when two are the
;;;; same, so the tests can hold the library's answers against it.

(in-package #:cl-user)

(defpackage #:cl-structural-diff/generators
  (:use #:cl)
  (:import-from #:cl-structural-diff/harness #:rng-below)
  (:export
   ;; Trees.
   #:random-atom
   #:random-tree
   #:tree-children
   #:tree-size
   #:tree-paths
   #:tree-ref
   #:same-tree-p
   ;; Edits.
   #:edited-tree
   #:random-edit
   #:random-edits
   ;; Source text.
   #:random-source
   #:source-text
   #:random-source-pair))
(setf (documentation (find-package '#:cl-structural-diff/generators) t)
      "The generators of the tests of cl-structural-diff, in plain ANSI Common
Lisp: random trees as s-expressions, and random edits to them with a
description of each as plain data.")

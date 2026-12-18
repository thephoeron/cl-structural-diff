;;;; src/package.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The packages of cl-structural-diff: one for the conditions every layer
;;;; signals, one for each layer of the core (nodes, matching, edits), and
;;;; the top-level package CL-STRUCTURAL-DIFF, which exports every symbol
;;;; the others export (see src/cl-structural-diff.lisp).  Each layer
;;;; package uses only CL and the conditions package; a layer that builds
;;;; on another will import just the symbols it needs.  The layers export
;;;; nothing yet: they gain their exports milestone by milestone, as
;;;; BUILD-PLAN.md lays out.
;;;;
;;;; Each package gets its docstring from SETF DOCUMENTATION after its
;;;; DEFPACKAGE and not from DEFPACKAGE's :DOCUMENTATION option, because
;;;; ABCL 1.9.2 was seen to drop that option (in another library's CI, on
;;;; 2026-12-17).  SETF DOCUMENTATION on a package is standard.

(in-package #:cl-user)

(defpackage #:cl-structural-diff/conditions
  (:use #:cl)
  (:export #:structural-diff-condition
           #:structural-diff-error
           #:diff-fallback
           #:diff-fallback-reason
           #:diff-fallback-from
           #:diff-fallback-to))
(setf (documentation (find-package '#:cl-structural-diff/conditions) t)
      "The condition hierarchy of cl-structural-diff, shared by every layer.")

(defpackage #:cl-structural-diff/nodes
  (:use #:cl #:cl-structural-diff/conditions)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff/nodes) t)
      "The tree model: the node protocol, the in-memory front end and
content hashing.  It exports nothing yet (milestone M2 of BUILD-PLAN.md).")

(defpackage #:cl-structural-diff/matching
  (:use #:cl #:cl-structural-diff/conditions)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff/matching) t)
      "Matching the nodes of two trees.  It exports nothing yet (milestone
M3 of BUILD-PLAN.md).")

(defpackage #:cl-structural-diff/edits
  (:use #:cl #:cl-structural-diff/conditions)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff/edits) t)
      "Edit scripts as plain data, and the operations on them.  It exports
nothing yet (milestone M3 of BUILD-PLAN.md).")

(defpackage #:cl-structural-diff
  (:use #:cl
        #:cl-structural-diff/conditions
        #:cl-structural-diff/nodes
        #:cl-structural-diff/matching
        #:cl-structural-diff/edits)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff) t)
      "Structural diff, patch and merge for Lisp code and other trees.  It
exports every symbol the conditions package and the layer packages export.")

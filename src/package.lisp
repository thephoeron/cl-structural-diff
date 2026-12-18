;;;; src/package.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The packages of cl-structural-diff: one for the conditions every layer
;;;; signals, one for each layer of the core (nodes, matching, edits), one
;;;; for each front end (in-memory, so far), and the top-level package
;;;; CL-STRUCTURAL-DIFF, which exports every symbol the others export (see
;;;; src/cl-structural-diff.lisp).  Each layer package uses only CL and the
;;;; conditions package; a layer that builds on another will import just
;;;; the symbols it needs.  A front end uses the nodes package too, and no
;;;; layer of the core uses a front end: nothing in the core knows what a
;;;; cons is for.  The layers gain their exports milestone by milestone, as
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
           #:structural-diff-type-error
           #:circular-structure-error
           #:circular-structure-error-object
           #:diff-fallback
           #:diff-fallback-reason
           #:diff-fallback-from
           #:diff-fallback-to))
(setf (documentation (find-package '#:cl-structural-diff/conditions) t)
      "The condition hierarchy of cl-structural-diff, shared by every layer.")

(defpackage #:cl-structural-diff/nodes
  (:use #:cl #:cl-structural-diff/conditions)
  (:export #:node
           #:make-node
           #:node-kind
           #:node-label
           #:node-label-test
           #:node-children
           #:node-source-range
           #:node-trivia
           #:node-hash
           #:node-size
           #:node-equal))
(setf (documentation (find-package '#:cl-structural-diff/nodes) t)
      "The tree model: the node protocol, content hashing and the equality of
trees.  Nothing in it is specific to Lisp data or to Lisp source.")

(defpackage #:cl-structural-diff/matching
  (:use #:cl #:cl-structural-diff/conditions)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff/matching) t)
      "Matching the nodes of two trees.  It exports nothing yet.")

(defpackage #:cl-structural-diff/edits
  (:use #:cl #:cl-structural-diff/conditions)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff/edits) t)
      "Edit scripts as plain data, and the operations on them.  It exports
nothing yet.")

(defpackage #:cl-structural-diff/in-memory
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/nodes)
  (:export #:node-from-object
           #:object-parts))
(setf (documentation (find-package '#:cl-structural-diff/in-memory) t)
      "The in-memory front end: it makes trees of nodes from Lisp objects,
such as conses, vectors, strings and atoms.")

(defpackage #:cl-structural-diff
  (:use #:cl
        #:cl-structural-diff/conditions
        #:cl-structural-diff/nodes
        #:cl-structural-diff/matching
        #:cl-structural-diff/edits
        #:cl-structural-diff/in-memory)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff) t)
      "Structural diff, patch and merge for Lisp code and other trees.  It
exports every symbol the conditions package, the layer packages and the
front ends export.")

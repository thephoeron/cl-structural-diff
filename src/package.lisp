;;;; src/package.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The packages of cl-structural-diff: one for the conditions every layer
;;;; signals, one for each layer of the core (nodes, matching, edits), one
;;;; for each front end (in-memory and source), one for rendering, and the
;;;; top-level package CL-STRUCTURAL-DIFF, which exports every symbol the
;;;; others export (see src/cl-structural-diff.lisp).  Each layer package
;;;; uses only CL and the conditions package, and imports just the symbols
;;;; it needs from the layers it builds on.  A front end uses the nodes
;;;; package too, and no layer of the core uses a front end: nothing in the
;;;; core knows what a cons is for.  Rendering shows an edit script as a
;;;; Lisp object, so it builds on the in-memory front end and is not part
;;;; of the core.  The layers gain their exports milestone by milestone, as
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
           #:edit-error
           #:edit-error-edit
           #:edit-error-reason
           #:diff-fallback
           #:diff-fallback-reason
           #:diff-fallback-from
           #:diff-fallback-to
           #:source-encoding-error
           #:source-encoding-error-offset
           #:merge-conflict
           #:merge-conflict-conflict))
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
           #:node-equal)
  (:intern #:label-equal #:code-point-at))
(setf (documentation (find-package '#:cl-structural-diff/nodes) t)
      "The tree model: the node protocol, content hashing and the equality of
trees.  Nothing in it is specific to Lisp data or to Lisp source.")

(defpackage #:cl-structural-diff/matching
  (:use #:cl #:cl-structural-diff/conditions)
  (:import-from #:cl-structural-diff/nodes
                #:node-kind #:node-label #:node-label-test #:node-children
                #:node-hash #:node-size #:node-equal #:label-equal)
  (:export #:level-equal-p
           #:equivalent-p
           #:similarity)
  (:intern #:match-trees #:pair #:free-p #:occurrences #:occ-at #:occ-node
           #:occ-parent #:occ-index #:occ-path #:occ-children #:occ-partner
           #:occ-forced #:occ-stays #:occ-edit))
(setf (documentation (find-package '#:cl-structural-diff/matching) t)
      "Matching the nodes of two trees, the equality of trees at a semantic
level, and the similarity of two trees.")

(defpackage #:cl-structural-diff/edits
  (:use #:cl #:cl-structural-diff/conditions)
  (:import-from #:cl-structural-diff/nodes
                #:node #:make-node #:node-kind #:node-label #:node-label-test
                #:node-children #:node-source-range #:node-trivia #:node-hash
                #:node-size #:node-equal)
  (:import-from #:cl-structural-diff/matching
                #:level-equal-p #:match-trees #:pair #:free-p #:occurrences
                #:occ-at #:occ-node #:occ-parent #:occ-index #:occ-path
                #:occ-children #:occ-partner #:occ-forced #:occ-stays #:occ-edit)
  (:export #:diff
           #:apply-edits
           #:invert
           #:edits-overlap-p
           #:script-to-sexp
           #:sexp-to-script
           #:edit-script
           #:script-edits
           #:script-regions
           #:edit
           #:edit-kind
           #:edit-path
           #:edit-place
           #:edit-tree
           #:edit-shape
           #:edit-provenance
           #:equal-region
           #:region-base-path
           #:region-target-path
           #:region-layout-changed-p
           #:region-provenance
           #:provenance
           #:provenance-definition
           #:provenance-granularity
           #:provenance-level
           #:provenance-fallback)
  (:intern #:check-node #:edit-list #:prepare
           ;; The merge makes edits and scripts, and walks paths, as this
           ;; package does.
           #:make-edit #:make-edit-script #:make-provenance #:under-p #:edit-landing))
(setf (documentation (find-package '#:cl-structural-diff/edits) t)
      "Edit scripts as plain data, and the operations on them: DIFF makes
one, APPLY-EDITS applies one, INVERT undoes one, and SCRIPT-TO-SEXP and
SEXP-TO-SCRIPT print one and read it back.")

(defpackage #:cl-structural-diff/in-memory
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/nodes)
  (:export #:node-from-object
           #:object-from-node
           #:object-parts)
  (:intern #:object-from-parts))
(setf (documentation (find-package '#:cl-structural-diff/in-memory) t)
      "The in-memory front end: it makes trees of nodes from Lisp objects,
such as conses, vectors, strings and atoms, and objects back from trees.")

(defpackage #:cl-structural-diff/source
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/nodes)
  (:import-from #:cl-structural-diff/nodes #:code-point-at)
  (:export #:read-source
           #:read-source-file
           #:write-source
           #:round-trip-p
           #:source-range-start
           #:source-range-end
           #:source-range-start-line
           #:source-range-start-column
           #:source-range-end-line
           #:source-range-end-column)
  ;; The source diff counts code points and lines as the reader does, and
  ;; the git command decodes files as the reader does.
  (:intern #:code-point-offsets #:line-starts #:decode-utf-8 #:encode-utf-8))
(setf (documentation (find-package '#:cl-structural-diff/source) t)
      "The source front end: it reads Common Lisp source text into a tree of
nodes that keeps every character, comments and white space included, and
writes the tree back to the same text.")

(defpackage #:cl-structural-diff/source-diff
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/nodes
        #:cl-structural-diff/source)
  (:import-from #:cl-structural-diff/nodes #:code-point-at)
  (:import-from #:cl-structural-diff/source #:code-point-offsets #:line-starts)
  (:import-from #:cl-structural-diff/edits
                #:diff #:edit-kind #:edit-path #:edit-place #:edit-tree #:edit-shape
                #:edit-list #:check-node #:prepare)
  (:import-from #:cl-structural-diff/matching
                #:occ-at #:occ-node #:occ-children #:occ-index #:occ-parent #:occ-path)
  (:export #:top-level-key
           #:diff-source
           #:patch-source)
  ;; The merge reads its sources as DIFF-SOURCE does, and the description
  ;; of a diff of source is made from the view.
  (:intern #:source-tree #:view #:segment-text #:segment-styles #:segment-change
           #:style-kind #:style-change #:in-base-p #:in-target-p #:base-only-p
           #:target-only-p #:side-text #:code-point-length #:line-end-at #:ranger
           #:layout-only-p #:shown-shapes))
(setf (documentation (find-package '#:cl-structural-diff/source-diff) t)
      "The source diff: Common Lisp source diffed with its top-level forms
paired by key, and patched so that only what changed changes.")

(defpackage #:cl-structural-diff/rendering
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/edits)
  (:import-from #:cl-structural-diff/edits
                #:check-node #:edit-list #:prepare #:make-provenance)
  (:import-from #:cl-structural-diff/matching
                #:occ-at #:occ-node #:occ-children)
  (:import-from #:cl-structural-diff/nodes
                #:node #:node-kind #:node-label #:node-children #:node-trivia)
  (:import-from #:cl-structural-diff/source #:code-point-offsets #:line-starts)
  (:import-from #:cl-structural-diff/in-memory
                #:object-from-parts)
  (:import-from #:cl-structural-diff/source-diff
                #:diff-source #:view #:segment-text #:segment-styles #:segment-change
                #:style-kind #:style-change #:in-base-p #:in-target-p #:base-only-p
                #:target-only-p #:side-text #:code-point-length #:line-end-at #:ranger
                #:layout-only-p #:shown-shapes)
  (:export #:describe-diff
           #:diff-description
           #:description-definition
           #:description-level
           #:description-changes
           #:description-parts
           #:change
           #:change-number
           #:change-kind
           #:change-level
           #:change-group
           #:change-record
           #:change-base
           #:change-target
           #:change-side
           #:conflict-region
           #:conflict-region-number
           #:conflict-region-start
           #:conflict-region-end
           #:conflict-region-kept
           #:conflict-region-ours
           #:conflict-region-theirs
           #:part
           #:part-text
           #:part-marks
           #:part-change
           #:part-base-start
           #:part-target-start
           #:render-markers
           #:marker
           #:marker-kind
           #:marker-number
           #:marker-parts
           #:marker-side
           #:source-token
           #:source-token-text
           #:source-form
           #:source-form-prefix
           #:source-form-parts
           #:source-form-suffix
           #:render-source-diff
           #:source-changes
           #:render-html
           #:html-stylesheet
           #:write-stylesheet
           #:check-output-targets)
  ;; The view of a merge, in the merge package, is made with these.
  (:intern #:description-table #:change-edits #:make-conflict-region #:marker-tree #:make-marker
           #:side-letter #:walk-markers #:shown-styles #:mark-number #:open-mark #:render-inline
           #:check-text-options #:check-html-options #:html-marks #:html-pieces-inline
           #:write-page-head #:write-diff-head #:write-escaped #:attribute-text #:html-elements
           #:definition-name #:level-name #:counted #:side-texts #:*opened* #:*prefix*))
(setf (documentation (find-package '#:cl-structural-diff/rendering) t)
      "The output targets of a diff, all made from one description of it:
the marker tree, the text view, the changed ranges as data, and HTML with
CSS.")

(defpackage #:cl-structural-diff/merge
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/nodes
        #:cl-structural-diff/source)
  (:import-from #:cl-structural-diff/nodes #:label-equal #:code-point-at)
  (:import-from #:cl-structural-diff/source-diff #:code-point-length #:ranger)
  (:import-from #:cl-structural-diff/source #:code-point-offsets #:line-starts)
  ;; The view of a merge (src/merge-view.lisp) is made from the
  ;; description of a diff, as the output targets of a diff are.
  (:import-from #:cl-structural-diff/rendering
                #:describe-diff #:description-definition #:description-level
                #:description-changes #:description-parts #:description-table
                #:change-kind #:change-edits #:change-side #:change-group #:change-level
                #:change-record #:change-base #:change-target #:change-number
                #:part-text #:part-marks #:part-change #:part-base-start #:part-target-start
                #:make-conflict-region #:conflict-region-number #:conflict-region-start
                #:conflict-region-end #:conflict-region-kept #:conflict-region-ours
                #:conflict-region-theirs
                #:marker-tree #:make-marker #:marker #:marker-kind #:marker-number #:marker-parts
                #:marker-side #:side-letter #:walk-markers
                #:shown-styles #:mark-number #:open-mark #:render-inline #:check-text-options
                #:check-html-options #:html-marks #:html-pieces-inline #:write-page-head
                #:write-diff-head #:write-escaped #:attribute-text #:html-elements
                #:definition-name #:level-name #:counted #:side-texts
                #:*opened* #:*prefix*)
  (:import-from #:cl-structural-diff/edits
                #:diff #:apply-edits #:check-node #:edit-list #:edit-kind #:edit-path
                #:edit-place #:edit-tree #:edit-shape #:edit-provenance #:make-edit
                #:make-edit-script #:script-edits #:make-provenance #:provenance-fallback
                #:under-p #:edit-landing)
  (:import-from #:cl-structural-diff/source-diff #:diff-source #:patch-source #:source-tree)
  (:export #:merge-scripts
           #:merge-trees
           #:merge-source
           #:conflict
           #:conflict-kind
           #:conflict-ours
           #:conflict-theirs
           #:take-ours
           #:take-theirs
           #:take-base
           #:take-both
           #:describe-merge
           #:merge-description
           #:merge-description-diff
           #:merge-description-definition
           #:merge-description-level
           #:merge-description-changes
           #:merge-description-conflicts
           #:merge-description-merged
           #:render-merge-markers
           #:render-merge
           #:merge-changes
           #:render-merge-html
           #:check-merge-targets)
  ;; The git command merges lines, and diffs them, as MERGE-SOURCE does.
  (:intern #:text-lines #:line-operations #:merge-lines #:write-merged))
(setf (documentation (find-package '#:cl-structural-diff/merge) t)
      "Three-way merge: two edit scripts, two trees or two sources made from
one base merged into one, with conflicts as data and restarts.")

(defpackage #:cl-structural-diff/git
  (:use #:cl #:cl-structural-diff/conditions #:cl-structural-diff/source-diff)
  (:import-from #:cl-structural-diff/source #:decode-utf-8 #:encode-utf-8)
  (:import-from #:cl-structural-diff/rendering #:render-source-diff)
  (:import-from #:cl-structural-diff/merge #:merge-source
                #:text-lines #:line-operations #:merge-lines #:write-merged)
  (:export #:git-diff
           #:git-merge)
  ;; The tests bind them to reach the fallback for a failed structural diff
  ;; and merge.
  (:intern #:*structural-view* #:*structural-merge*))
(setf (documentation (find-package '#:cl-structural-diff/git) t)
      "The command git calls as an external diff, and git difftool's
command, as the function GIT-DIFF, and the command git calls as a merge
driver, as the function GIT-MERGE.")

(defpackage #:cl-structural-diff
  (:use #:cl
        #:cl-structural-diff/conditions
        #:cl-structural-diff/nodes
        #:cl-structural-diff/matching
        #:cl-structural-diff/edits
        #:cl-structural-diff/in-memory
        #:cl-structural-diff/source
        #:cl-structural-diff/source-diff
        #:cl-structural-diff/rendering
        #:cl-structural-diff/merge
        #:cl-structural-diff/git)
  (:export))
(setf (documentation (find-package '#:cl-structural-diff) t)
      "Structural diff, patch and merge for Lisp code and other trees.  It
exports every symbol the conditions package, the layer packages, the
front ends and the rendering package export.")

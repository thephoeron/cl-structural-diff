;;;; tests/package.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

(in-package #:cl-user)

(defpackage #:cl-structural-diff/tests
  (:use #:cl
        #:cl-structural-diff/harness
        #:cl-structural-diff/generators
        #:cl-structural-diff)
  ;; The few lines that judge a self-test are internal to the harness.  The
  ;; group BOOTSTRAP tests them directly.
  (:import-from #:cl-structural-diff/harness #:self-test-result)
  ;; One step of the hash is internal to the nodes.  The group NODES holds
  ;; it against the published answers of the generator it is taken from.
  (:import-from #:cl-structural-diff/nodes #:mix #:mix-string)
  ;; The pool of atoms is internal to the generators.  The group
  ;; TREE-GENERATORS checks that every one of them is drawn.
  (:import-from #:cl-structural-diff/generators #:*atoms*)
  ;; The exact tree edit distance, the matcher's own measure, is internal
  ;; to the matching layer.  The group MATCHING holds it against known
  ;; answers, and the group PROPERTIES and the tool ted-ratio.lisp hold
  ;; scripts against it.
  (:import-from #:cl-structural-diff/matching #:tree-edit-distance)
  ;; A tree as plain data is internal to the edits layer.  The tests write
  ;; scripts by hand with it.
  (:import-from #:cl-structural-diff/edits #:node-to-sexp #:edit-landing)
  ;; Decoding UTF-8, and the comparison inside ROUND-TRIP-P, are internal to
  ;; the source front end.  The groups SOURCE and SOURCE-FILES test them
  ;; directly, with input that READ-SOURCE-FILE and ROUND-TRIP-P never give
  ;; them.
  (:import-from #:cl-structural-diff/source #:decode-utf-8 #:round-trip-difference)
  ;; The function that makes the structural diff of the git command is
  ;; internal to it.  The group GIT-COMMAND binds it to one that fails, to
  ;; reach the fallback that no known text reaches.
  (:import-from #:cl-structural-diff/git #:*structural-view* #:*structural-merge*)
  ;; The merge of lines, and the fallback of MERGE-SOURCE to it, are internal
  ;; to the merge.  The groups MERGE-LINES and MERGE-SOURCE test them
  ;; directly, with conflicts the source merge makes only for trees over
  ;; the node budget.
  (:import-from #:cl-structural-diff/merge #:merge-lines #:text-lines #:write-merged
                #:line-fallback #:make-conflict #:*merge-base*)
  (:export #:test-all
           #:*export-table*
           #:*tested-packages*))
(setf (documentation (find-package '#:cl-structural-diff/tests) t)
      "The tests of cl-structural-diff, of its own test harness and of its
generators.")

;;; A package with a known set of external symbols, for the tests of the
;;; export check.  DELTA is internal on purpose.
(defpackage #:cl-structural-diff/tests/probe
  (:use)
  (:export #:gamma #:alpha #:beta)
  (:intern #:delta))

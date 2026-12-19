;;;; tests/export-table.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The table that says, for every exported symbol, which tests test it.
;;;; A symbol is followed by the names of groups (symbols) and of self-tests
;;;; (strings).  The group EXPORTS walks the external symbols of the
;;;; packages against it, so exporting a symbol without adding it here, with
;;;; a test that mentions it, fails the suite.

(in-package #:cl-structural-diff/tests)

(defparameter *tested-packages*
  (append *library-packages* '("CL-STRUCTURAL-DIFF/HARNESS" "CL-STRUCTURAL-DIFF/GENERATORS"))
  "The names of the packages whose external symbols must each have a test:
the library's packages, the harness's and the generators'.")

(defparameter *export-table*
  '(;; The library.
    (structural-diff-condition conditions)
    (structural-diff-error conditions)
    (diff-fallback conditions)
    (diff-fallback-reason conditions)
    (diff-fallback-from conditions)
    (diff-fallback-to conditions)
    (structural-diff-type-error conditions nodes)
    (circular-structure-error conditions in-memory)
    (circular-structure-error-object conditions in-memory)
    (node nodes)
    (make-node nodes)
    (node-kind nodes in-memory)
    (node-label nodes in-memory)
    (node-label-test nodes in-memory)
    (node-children nodes in-memory)
    (node-source-range nodes)
    (node-trivia nodes)
    (node-hash nodes in-memory)
    (node-size nodes in-memory)
    (node-equal nodes in-memory)
    (node-from-object in-memory)
    (object-parts in-memory)
    (object-from-node objects-from-trees edit-scripts applying-edits)
    (edit-error conditions printing-scripts)
    (edit-error-edit conditions printing-scripts)
    (edit-error-reason conditions printing-scripts)
    (level-equal-p matching)
    (equivalent-p matching)
    (similarity matching)
    (diff matching edit-scripts properties)
    (apply-edits applying-edits properties)
    (invert inverting properties)
    (edits-overlap-p overlapping)
    (script-to-sexp printing-scripts properties)
    (sexp-to-script printing-scripts properties)
    (edit-script edit-scripts)
    (script-edits edit-scripts applying-edits)
    (script-regions edit-scripts)
    (edit edit-scripts)
    (edit-kind edit-scripts)
    (edit-path edit-scripts)
    (edit-place edit-scripts)
    (edit-tree edit-scripts)
    (edit-shape edit-scripts)
    (edit-provenance edit-scripts)
    (equal-region edit-scripts)
    (region-base-path edit-scripts)
    (region-target-path edit-scripts)
    (region-layout-changed-p edit-scripts)
    (region-provenance edit-scripts inverting)
    (provenance edit-scripts)
    (provenance-definition edit-scripts inverting)
    (provenance-granularity edit-scripts)
    (provenance-level edit-scripts inverting)
    (provenance-fallback edit-scripts)
    (render-markers rendering level-markers)
    (marker rendering)
    (marker-kind rendering)
    (marker-number rendering)
    (marker-parts rendering)
    (read-source source)
    (read-source-file source-files)
    (write-source source source-files source-properties)
    (round-trip-p source source-properties)
    (source-range-start source)
    (source-range-end source)
    (source-range-start-line source)
    (source-range-start-column source)
    (source-range-end-line source)
    (source-range-end-column source)
    (source-encoding-error conditions source-files)
    (source-encoding-error-offset conditions source-files)
    (top-level-key source-keys)
    (diff-source source-diff source-patching source-diff-properties)
    (patch-source source-patching source-diff-properties)
    (render-source-diff source-rendering level-text)
    (source-changes source-changes source-diff-properties level-text)
    (describe-diff description)
    (diff-description description)
    (description-definition description)
    (description-level description)
    (description-changes description)
    (description-parts description)
    (change description)
    (change-number description)
    (change-kind description)
    (change-level description)
    (change-group description)
    (change-record description)
    (change-base description)
    (change-target description)
    (change-side merge-description)
    (conflict-region merge-description)
    (conflict-region-number merge-description)
    (conflict-region-start merge-description)
    (conflict-region-end merge-description)
    (conflict-region-kept merge-description)
    (conflict-region-ours merge-description)
    (conflict-region-theirs merge-description)
    (marker-side merge-views)
    (part description)
    (part-text description)
    (part-marks description)
    (part-change description)
    (part-base-start description)
    (part-target-start description)
    (source-token level-markers)
    (source-token-text level-markers)
    (source-form level-markers)
    (source-form-prefix level-markers)
    (source-form-parts level-markers)
    (source-form-suffix level-markers)
    (render-html html html-properties)
    (html-stylesheet html)
    (write-stylesheet html)
    (check-output-targets output-target-checks)
    (git-diff git-command)
    (git-merge git-merge)
    (merge-conflict merge-scripts)
    (merge-conflict-conflict merge-scripts)
    (merge-scripts merge-scripts merge-properties)
    (merge-trees merge-trees)
    (merge-source merge-source merge-properties)
    (conflict merge-scripts)
    (conflict-kind merge-scripts)
    (conflict-ours merge-scripts)
    (conflict-theirs merge-scripts)
    (take-ours merge-scripts)
    (take-theirs merge-scripts)
    (take-base merge-scripts)
    (take-both merge-scripts)
    (describe-merge merge-description)
    (merge-description merge-description)
    (merge-description-diff merge-description)
    (merge-description-definition merge-description)
    (merge-description-level merge-description)
    (merge-description-changes merge-description)
    (merge-description-conflicts merge-description)
    (merge-description-merged merge-description)
    (render-merge merge-views)
    (render-merge-markers merge-views)
    (merge-changes merge-views)
    (render-merge-html merge-views)
    (check-merge-targets merge-target-checks)
    ;; The generators.
    (random-atom tree-generators)
    (random-tree tree-generators in-memory)
    (tree-children tree-generators)
    (tree-size tree-generators in-memory)
    (tree-paths tree-generators)
    (tree-ref tree-generators)
    (same-tree-p tree-generators in-memory)
    (edited-tree tree-generators)
    (random-edit tree-generators)
    (random-edits tree-generators in-memory)
    (random-source source-properties)
    (source-text source-generators source-properties)
    (random-source-pair source-pair-generator)
    ;; The harness: random numbers.
    (make-rng "rng: known answers of SplitMix64"
              "rng: the seed counts modulo 2^64, all 64 bits of it")
    (rng-next "rng: known answers of SplitMix64")
    (rng-below "rng-below: stays in range and reaches every value"
               "rng-below: the smallest and the largest limit"
               "rng-below: throws away a value past the last whole multiple"
               "rng-below: refuses a limit out of range")
    (string-seed "string-seed: known answers of FNV-1a")
    ;; The harness: results.
    (result-group "check: passes on true, fails on false, keeps the order")
    (result-description "check: passes on true, fails on false, keeps the order")
    (result-passed-p "check: passes on true, fails on false, keeps the order")
    (result-form "check: records its form unevaluated")
    (result-detail "check-none: passes on the empty list and lists the problems otherwise")
    (result-trials "check-trials: sizes rise from 0 to the largest")
    ;; The harness: checks.
    (check "check: passes on true, fails on false, keeps the order"
           "check: records its form unevaluated"
           "check: returns whether it passed")
    (check-none "check-none: passes on the empty list and lists the problems otherwise")
    (check-trials "check-trials: sizes rise from 0 to the largest"
                  "check-trials: the default is 100 trials up to size 20"
                  "check-trials: one trial has size 0"
                  "check-trials: the body gets the trial's generator and size"
                  "check-trials: stops at the first failure and says which trial"
                  "check-trials: seeds depend on the seed, the group and the description"
                  "check-trials: refuses a count below 1")
    (signals-p "signals-p: sees the condition it is asked about"
               "signals-p: leaves other conditions alone")
    (run-trial "check-trials: a failed trial replays from its seed and size")
    ;; The harness: groups and self-tests.
    (define-group "define-group: keeps the order and replaces in place")
    (define-self-test bootstrap)
    (*groups* "define-group: keeps the order and replaces in place")
    (*self-tests* bootstrap)
    (find-test "find-test: finds groups by symbol and self-tests by string")
    (call-as-group "groups: an escaped error is one failed check and ends the group"
                   "groups: an error outside any check is named so"
                   "groups: an error in a trial names the trial's seed and size"
                   "groups: a serious condition that is not an error is caught too"
                   "groups: a condition that is not serious does not end the group")
    ;; The harness: running and reporting.
    (*seed* "check-trials: a failed trial replays from its seed and size"
            "check-trials: seeds depend on the seed, the group and the description"
            "run-all: self-tests first, then the groups, under the seed")
    (run-groups "define-group: keeps the order and replaces in place")
    (run-self-tests bootstrap)
    (run-all "run-all: self-tests first, then the groups, under the seed"
             "run-all: no group runs when a self-test fails")
    (run-all-or-fail "run-all-or-fail: true on a pass, an error otherwise")
    (tests-failed "run-all-or-fail: true on a pass, an error otherwise")
    (report "report: a line per check, the form and detail of a failure, the counts"
            "report: one check, and an error that escaped")
    (all-passed-p "verdict: a run passes when it has results and all of them passed")
    (exit-code "verdict: a run passes when it has results and all of them passed")
    ;; The harness: the table of exported symbols.
    (external-symbols "external-symbols: sorted by name, internal ones left out")
    (mentions-p "mentions-p: walks conses and nothing else")
    (export-problems exports
                     "export-problems: the registries default to the real ones"))
  "For every exported symbol of the library, of the harness and of the
generators, the tests that test it.")

(define-group exports
  (check-none "every exported symbol has a test that mentions it"
              (export-problems *tested-packages* *export-table*)))

;;;; src/description.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The description of a diff: DESCRIBE-DIFF describes an edit script on
;;;; the tree it was made against once, for every output target.  The
;;;; marker tree, the text view, the ranges and HTML all read it, so that a
;;;; later level or a later target is added in one place.
;;;;
;;;; A description holds:
;;;;
;;;;   the definition and the level the diff was made with;
;;;;   the changes, numbered from 1 in reading order, each with its kind,
;;;;     level, group and record (the provenance of its edit), and where
;;;;     it is on each side;
;;;;   for source, the parts of the view: the text of both sides in order,
;;;;     each piece with the marks it is shown in and the change it is part
;;;;     of.
;;;;
;;;; The kinds of change are :insert, :delete, :replace, :move, :wrap and
;;;; :unwrap, which change the tree, and :comment and :layout, which
;;;; change only the trivia.  At level 1, layout is what the level sets
;;;; aside as equal: a target shows it only on request, and never as a
;;;; plain change.

(in-package #:cl-structural-diff/rendering)

(defstruct (diff-description (:conc-name description-)
                             (:constructor make-description
                                 (definition level changes parts source-p base edits table))
                             (:copier nil) (:predicate nil))
  "The description of a diff: the DEFINITION and the LEVEL it was made
with, its CHANGES in reading order, and for source its PARTS, the text of
the view in order.  SOURCE-P is true when the base is source.  BASE is
the tree, EDITS the edits, and TABLE maps each edit, and each change of
trivia, to its change."
  definition level changes parts source-p base edits table)

;;; SIDE is not in the constructor's lambda list, so it needs its own
;;; initial value: without one, reading it is undefined (CLHS 3.4.6), and
;;; Clasp leaves the slot unbound.
(defstruct (change (:constructor make-change (kind level group record base target edits))
                   (:copier nil) (:predicate nil))
  "A change in a description: its NUMBER, from 1 in reading order; its
KIND; the semantic LEVEL it was found at; its GROUP, (:move n), (:wrap n)
or (:unwrap n), or NIL; its RECORD, the provenance of its edit; where it
is in the BASE and in the TARGET; the EDITS it stands for; and, in the
description of a merge, the SIDE it came from, :OURS, :THEIRS or :BOTH,
or NIL in a diff."
  (number 0) kind level group record base target edits (side nil))

(defstruct (conflict-region (:constructor make-conflict-region (number start end kept ours theirs))
                            (:copier nil) (:predicate nil))
  "A place in the text of a merge where the two sides conflict: its NUMBER,
from 1 in the order of the text; where it is in the merged text, from the
code point START below END, whole lines; the text the merge KEEPS there,
the base with what was taken on those lines; and OURS and THEIRS, the
lines each side has there."
  number start end kept ours theirs)

(defstruct (part (:constructor make-part (text marks change base-start target-start))
                 (:copier nil) (:predicate nil))
  "A piece of the text of a description of source: its TEXT, the MARKS it
is shown in, innermost first, each a pair (kind . change), the CHANGE it
is part of, or NIL, and where it starts in the base and in the target, in
code points, or NIL on a side it is not in."
  text marks change base-start target-start)

(setf (documentation 'description-definition 'function)
      "The definition a diff was made with, of its description."
      (documentation 'description-level 'function)
      "The semantic level a diff was made at, of its description."
      (documentation 'description-changes 'function)
      "The changes of a description, CHANGEs in reading order."
      (documentation 'description-parts 'function)
      "For source, the PARTs of a description: the text of the view, in
order."
      (documentation 'change-number 'function)
      "The number of a CHANGE, from 1 in reading order."
      (documentation 'change-kind 'function)
      "The kind of a CHANGE: :INSERT, :DELETE, :REPLACE, :MOVE, :WRAP,
:UNWRAP, :COMMENT or :LAYOUT."
      (documentation 'change-level 'function)
      "The semantic level a CHANGE was found at."
      (documentation 'change-group 'function)
      "The group of a CHANGE, (:MOVE n), (:WRAP n) or (:UNWRAP n), or NIL."
      (documentation 'change-record 'function)
      "The provenance of the edit of a CHANGE."
      (documentation 'change-base 'function)
      "Where a CHANGE is in the base: for source, a list of source ranges;
otherwise, the path of its edit."
      (documentation 'change-target 'function)
      "Where a CHANGE is in the target: for source, a list of source ranges;
otherwise, its place."
      (documentation 'change-side 'function)
      "In the description of a merge, the side a CHANGE came from, :OURS,
:THEIRS or :BOTH, or NIL for layout the view makes; NIL in a diff."
      (documentation 'conflict-region-number 'function)
      "The number of a CONFLICT-REGION, from 1 in the order of the text."
      (documentation 'conflict-region-start 'function)
      "Where the lines of a CONFLICT-REGION start in the merged text, in code
points."
      (documentation 'conflict-region-end 'function)
      "Where the lines of a CONFLICT-REGION end in the merged text, in code
points."
      (documentation 'conflict-region-kept 'function)
      "The text the merge keeps at a CONFLICT-REGION: the base, with what was
taken on those lines."
      (documentation 'conflict-region-ours 'function)
      "Our lines at a CONFLICT-REGION, or the empty string."
      (documentation 'conflict-region-theirs 'function)
      "Their lines at a CONFLICT-REGION, or the empty string."
      (documentation 'part-text 'function)
      "The text of a PART."
      (documentation 'part-marks 'function)
      "The marks a PART is shown in, innermost first, each a pair (mark .
change)."
      (documentation 'part-change 'function)
      "The change a PART is part of, or NIL."
      (documentation 'part-base-start 'function)
      "Where a PART starts in the base, in code points, or NIL when it is not
in the base."
      (documentation 'part-target-start 'function)
      "Where a PART starts in the target, in code points, or NIL when it is
not in the target.")

(defun script-provenance (script source-p)
  "The provenance of the first edit or region of SCRIPT, or, when it has
none, one with the definition :COMMON-LISP for source and none otherwise,
at level 1."
  (let ((first (if (typep script 'edit-script)
                   (or (first (script-edits script)) (first (script-regions script)))
                   (first script))))
    (cond ((typep first 'edit) (edit-provenance first))
          ((typep first 'equal-region) (region-provenance first))
          (t (make-provenance :definition (and source-p :common-lisp))))))

(defun source-p (base)
  "True if BASE is source: a string or a tree of kind :SOURCE."
  (or (stringp base) (and (typep base 'node) (eq (node-kind base) :source))))

(defun trivia-kind (edit node)
  "The kind of change the :TRIVIA edit EDIT makes to NODE: :LAYOUT when it
changes white space only, and :COMMENT otherwise."
  (let ((old (node-trivia node))
        (new (edit-tree edit)))
    (if (loop for part in '(:before :dot :end)
              always (layout-only-p (getf old part) (getf new part)))
        :layout
        :comment)))

(defun describe-tree (base edits)
  "The changes of EDITS on the tree BASE, which is not source, in the
order of EDITS, and the table from each edit to its change."
  (multiple-value-bind (root removed landings) (prepare base edits)
    (let ((shown (shown-shapes root edits landings removed))
          (table (make-hash-table :test 'eq))
          (counts (list :move 0 :wrap 0 :unwrap 0))
          (changes '()))
      (flet ((group (kind)
               (list kind (incf (getf counts kind)))))
        (dolist (edit edits)
          (let ((owner (gethash edit shown)))
            (cond ((and owner (not (eq owner edit)))
                   ;; A move of a wrap or an unwrap shown as such is part
                   ;; of its change, which comes with the insert or the
                   ;; delete.
                   nil)
                  (t
                   (let* ((kind (cond (owner (edit-shape edit))
                                      ((eq (edit-kind edit) :trivia)
                                       (trivia-kind edit (occ-node (occ-at root (edit-path edit)))))
                                      (t (edit-kind edit))))
                          (change (make-change kind (provenance-level (edit-provenance edit))
                                               (and (member kind '(:move :wrap :unwrap)) (group kind))
                                               (edit-provenance edit)
                                               (edit-path edit) (edit-place edit)
                                               (if owner
                                                   (loop for other in edits
                                                         when (eq (gethash other shown) edit)
                                                           collect other)
                                                   (list edit)))))
                     (dolist (other (change-edits change))
                       (setf (gethash other table) change))
                     (push change changes)))))))
      (values (nreverse changes) table))))

(defun intervals (spans)
  "SPANS, a list of (start . end), merged where one ends where the next
starts, in order."
  (let ((merged '()))
    (dolist (span (sort (copy-list spans) #'< :key #'car))
      (if (and merged (= (cdr (first merged)) (car span)))
          (setf (cdr (first merged)) (cdr span))
          (push (cons (car span) (cdr span)) merged)))
    (nreverse merged)))

(defun describe-source (base script provenance)
  "The changes and the parts of SCRIPT on the source BASE, and the tree of
BASE, the edits and the table from each key of the view to its change."
  (multiple-value-bind (segments tree edits shown numbers) (view base script)
    (let* ((base-text (side-text segments #'in-base-p))
           (target-text (side-text segments #'in-target-p))
           (base-range (ranger base-text))
           (target-range (ranger target-text))
           (spans (make-hash-table :test 'eq))
           (order '())
           (table (make-hash-table :test 'eq))
           (counts (list :wrap 0 :unwrap 0))
           (placed '())
           (base-at 0)
           (target-at 0))
      ;; Where each segment starts on each side.
      (dolist (segment segments)
        (let ((length (code-point-length (segment-text segment)))
              (in-base (in-base-p segment))
              (in-target (in-target-p segment)))
          (push (list segment (and in-base base-at) (and in-target target-at)) placed)
          (when in-base (incf base-at length))
          (when in-target (incf target-at length))))
      (setf placed (nreverse placed))
      ;; A segment counts for its own change, and for every move it is
      ;; shown inside: a move's text holds the changes made inside it.
      (loop for (segment base-start target-start) in placed
            for length = (code-point-length (segment-text segment))
            do (dolist (key (remove-duplicates
                             (remove-if (lambda (key) (or (null key) (eq key :gap)))
                                        (cons (segment-change segment)
                                              (loop for style in (segment-styles segment)
                                                    when (member (style-kind style)
                                                                 '(:move-from :move-to))
                                                      collect (style-change style))))))
                 (unless (gethash key spans)
                   (push key order)
                   (setf (gethash key spans) (list '() '())))
                 (let ((entry (gethash key spans)))
                   (when base-start
                     (push (cons base-start (+ base-start length)) (first entry)))
                   (when target-start
                     (push (cons target-start (+ target-start length)) (second entry))))))
      ;; A wrap shown as such holds, in the base, the nodes it takes in,
      ;; and an unwrap, in the target, the children it lets go: the text
      ;; of that side between the first and the last of its own text.
      (dolist (key order)
        (when (and (typep key 'edit) (gethash key shown))
          (let* ((positions (loop for (segment) in placed
                                  for index from 0
                                  when (eq (segment-change segment) key)
                                    collect index))
                 (wrap (eq (edit-kind key) :insert))
                 (entry (gethash key spans)))
            (loop for (segment base-start target-start) in placed
                  for index from 0
                  for length = (code-point-length (segment-text segment))
                  do (when (< (first positions) index (car (last positions)))
                       (if wrap
                           (when base-start
                             (push (cons base-start (+ base-start length)) (first entry)))
                           (when target-start
                             (push (cons target-start (+ target-start length)) (second entry)))))))))
      (let ((changes '()))
        (dolist (key (nreverse order))
          (let* ((edit (cond ((typep key 'edit) key)
                             ((eq (first key) :trivia) (third key))))
                 (kind (cond ((consp key)
                              (case (first key)
                                ((:trivia :dot) (second key))
                                (t :layout)))
                             ((gethash key shown) (edit-shape key))
                             (t (edit-kind key))))
                 (record (if edit (edit-provenance edit) provenance))
                 (entry (gethash key spans))
                 (bases (intervals (first entry)))
                 (targets (intervals (second entry))))
            (flet ((ranges (spans function)
                     (if (member kind '(:insert :delete))
                         (loop for span in spans
                               collect (funcall function (car span) (cdr span)))
                         (and spans
                              (list (funcall function (car (first spans))
                                             (cdr (car (last spans)))))))))
              (let ((change (make-change kind (provenance-level record)
                                         (case kind
                                           (:move (list :move (gethash key numbers)))
                                           ((:wrap :unwrap) (list kind (incf (getf counts kind)))))
                                         record
                                         (ranges bases base-range)
                                         (ranges targets target-range)
                                         (cond ((consp key) (and edit (list edit)))
                                               ((gethash key shown)
                                                (loop for other in edits
                                                      when (eq (gethash other shown) key)
                                                        collect other))
                                               (t (list key))))))
                (setf (gethash key table) change)
                (dolist (edit (change-edits change))
                  (unless (gethash edit table)
                    (setf (gethash edit table) change)))
                (push change changes)))))
        (values (nreverse changes)
                (loop for (segment base-start target-start) in placed
                      collect (make-part (segment-text segment)
                                         (loop for style in (segment-styles segment)
                                               collect (cons (style-kind style)
                                                             (gethash (style-change style) table)))
                                         (gethash (segment-change segment) table)
                                         base-start target-start))
                tree edits table)))))

(defun describe-diff (base script)
  "The description of SCRIPT, an edit script or a list of edits, on the
tree it was made against, BASE: a node, or for source a string.  It holds
the definition and the level of the diff, the changes in reading order,
and, for source, the parts of the text in order.  Every output target is
made from it.  An error of type EDIT-ERROR is signalled when the edits
don't fit BASE, as by APPLY-EDITS, and one of type
STRUCTURAL-DIFF-TYPE-ERROR when BASE is neither a node nor a string."
  (unless (or (stringp base) (typep base 'node))
    (error 'structural-diff-type-error :datum base :expected-type '(or node string)))
  (let* ((source-p (source-p base))
         (provenance (progn (edit-list script) (script-provenance script source-p))))
    (if source-p
        (multiple-value-bind (changes parts tree edits table) (describe-source base script provenance)
          (finish-description (make-description (provenance-definition provenance)
                                                (provenance-level provenance)
                                                changes parts t tree edits table)))
        (let ((edits (edit-list script)))
          (multiple-value-bind (changes table) (describe-tree base edits)
            (finish-description (make-description (provenance-definition provenance)
                                                  (provenance-level provenance)
                                                  changes '() nil base edits table)))))))

(defun finish-description (description)
  "Number the changes of DESCRIPTION from 1 and return it."
  (loop for change in (description-changes description)
        for number from 1
        do (setf (change-number change) number))
  description)

;;; Naming the definition and the level.

(defun definition-name (definition)
  "The name of DEFINITION for a reader: :COMMON-LISP is Common Lisp."
  (cond ((null definition) nil)
        ((stringp definition) definition)
        ((symbolp definition) (string-capitalize (substitute #\Space #\- (symbol-name definition))))
        (t (princ-to-string definition))))

(defun level-name (level)
  "The name of LEVEL for a reader."
  (if (eql level 1)
      "level 1 (layout)"
      (format nil "level ~A" level)))

(defun counted (count singular plural)
  (format nil "~D ~A" count (if (= count 1) singular plural)))

(defun summary (description layout)
  "One line that names the definition and the level of DESCRIPTION and
counts its changes, those of layout only when LAYOUT is true."
  (let ((words '()))
    (loop for (kind singular plural) in '((:replace "replacement" "replacements")
                                          (:insert "insertion" "insertions")
                                          (:delete "deletion" "deletions")
                                          (:move "move" "moves")
                                          (:wrap "wrap" "wraps")
                                          (:unwrap "unwrap" "unwraps")
                                          (:comment "changed comment" "changed comments")
                                          (:layout "change of layout" "changes of layout"))
          for count = (count kind (description-changes description) :key #'change-kind)
          do (when (and (plusp count) (or layout (not (eq kind :layout))))
               (push (counted count singular plural) words)))
    (setf words (nreverse words))
    (format nil "Compared~@[ as ~A~] at ~A: ~A."
            (definition-name (description-definition description))
            (level-name (description-level description))
            (cond ((null words) "no changes")
                  ((null (rest words)) (first words))
                  (t (format nil "~{~A~^, ~} and ~A" (butlast words) (car (last words))))))))

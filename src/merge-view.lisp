;;;; src/merge-view.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; A merge on the output targets.  DESCRIBE-MERGE merges two sources
;;;; made from one base, as MERGE-SOURCE does, and describes the merge
;;;; once: the diff from the base to the merged text, each change with the
;;;; side it came from, and each place where the sides conflict.  The four
;;;; output targets of a diff each have a merge form made from it:
;;;;
;;;;   RENDER-MERGE-MARKERS  the marker tree, under (:merge ...)
;;;;   RENDER-MERGE          the text view, inline
;;;;   MERGE-CHANGES         the changed ranges, and the conflicts, as data
;;;;   RENDER-MERGE-HTML     HTML with CSS
;;;;
;;;; CHECK-MERGE-TARGETS checks that all four show what the description
;;;; holds.  A conflict is shown where the merge keeps the base: whole
;;;; lines, the lines git's markers go around in the text MERGE-SOURCE
;;;; writes, which this view leaves as they are.  The text of a merge
;;;; reads, for each conflict:
;;;;
;;;;   [?1 kept
;;;;   the lines the merge keeps, the base, with what was taken on them
;;;;   |?1 ours
;;;;   our lines
;;;;   |?1 theirs
;;;;   their lines
;;;;   ?1]

(in-package #:cl-structural-diff/merge)

(defstruct (merge-description (:conc-name merge-description-)
                              (:constructor make-merge-description (diff conflicts merged))
                              (:copier nil) (:predicate nil))
  "The description of a merge: DIFF, the description of the diff from the
base to the merged text, whose changes each name the side they came from;
CONFLICTS, the places where the sides conflict, in the order of the text;
and MERGED, the merged text, with the base kept where they conflict."
  diff conflicts merged)

(setf (documentation 'merge-description-diff 'function)
      "The description of the diff from the base to the merged text, of a
MERGE-DESCRIPTION."
      (documentation 'merge-description-conflicts 'function)
      "The CONFLICT-REGIONs of a MERGE-DESCRIPTION, in the order of the text."
      (documentation 'merge-description-merged 'function)
      "The merged text of a MERGE-DESCRIPTION, with the base kept where the
sides conflict.")

(defun merge-description-definition (description)
  "The definition the merge DESCRIPTION was made with."
  (description-definition (merge-description-diff description)))

(defun merge-description-level (description)
  "The level the merge DESCRIPTION was made at."
  (description-level (merge-description-diff description)))

(defun merge-description-changes (description)
  "The changes the merge DESCRIPTION takes, in the order of the text, each
naming the side it came from (CHANGE-SIDE)."
  (description-changes (merge-description-diff description)))

;;; Merging.

(defun merge-sources (base ours theirs)
  "Merge the sources OURS and THEIRS made from BASE as MERGE-SOURCE does.
Five values: the tree of BASE, the merged script, the conflicts no
handler resolved, the texts of the merge with our side's edits and with
theirs where a conflict is kept, and the table of each merged edit's
side."
  (let* ((tree (source-tree base))
         (*merge-base* tree))
    (multiple-value-bind (script conflicts with-ours with-theirs sides)
        (handler-bind ((merge-conflict
                         (lambda (condition)
                           (let* ((conflict (merge-conflict-conflict condition))
                                  (edits (line-fallback conflict)))
                             (when edits
                               (invoke-restart (find-restart 'use-edits condition) edits))))))
          (merge-edits tree (diff-source tree ours) (diff-source tree theirs)))
      (values tree script conflicts
              (and conflicts (list (patch-source tree with-ours) (patch-source tree with-theirs)))
              sides))))

(defun conflict-regions (merged with-ours with-theirs)
  "The places of MERGED where the sides conflict, as CONFLICT-REGIONs: each
place where the lines of MERGED, the text with the base kept where a
conflict is, differ from those of WITH-OURS or WITH-THEIRS, the texts
with each side's edits there.  Where the two sides have the same lines
there, MERGE-SOURCE writes those lines with no markers, but the merge
still kept the base, so it is a conflict here, with the same lines on
both sides."
  (let ((offset 0)
        (number 0)
        (regions '()))
    (flet ((text (lines) (format nil "~{~A~}" lines)))
      (dolist (chunk (merge-lines (text-lines merged) (text-lines with-ours)
                                  (text-lines with-theirs) :resolve nil))
        (if (eq (first chunk) :stable)
            (incf offset (code-point-length (text (second chunk))))
            (destructuring-bind (kept ours theirs) (rest chunk)
              (let* ((kept (text kept))
                     (end (+ offset (code-point-length kept))))
                (push (make-conflict-region (incf number) offset end kept (text ours) (text theirs))
                      regions)
                (setf offset end))))))
    (nreverse regions)))

(defun describe-merge (base ours theirs)
  "Merge the sources OURS and THEIRS, each made from the source BASE, as
MERGE-SOURCE merges them, and describe the merge once for every output
target.  Each is a string or a tree READ-SOURCE made.  The description
holds the diff from BASE to the merged text, each change naming the side
it came from, :OURS, :THEIRS or :BOTH (CHANGE-SIDE), and each place where
the sides conflict and no handler of MERGE-CONFLICT resolved it, as a
CONFLICT-REGION: whole lines of the merged text, where it keeps the base,
with our lines and their lines.  Those are the places git's markers go
around in the text MERGE-SOURCE writes.  An error of type
STRUCTURAL-DIFF-TYPE-ERROR is signalled when a source is neither a string
nor a tree of source."
  (multiple-value-bind (tree script conflicts sides-texts sides) (merge-sources base ours theirs)
    (declare (ignore conflicts))
    (let* ((diff (describe-diff tree script))
           (merged (patch-source tree script)))
      (dolist (change (description-changes diff))
        (let ((found (remove-duplicates (loop for edit in (change-edits change)
                                               for side = (gethash edit sides)
                                               when side collect side))))
          (setf (change-side change)
                (cond ((rest found) :both)
                      (found (first found))
                      ;; A change the view makes with no edit of its own:
                      ;; layout has no side, anything else is the merge's.
                      ((eq (change-kind change) :layout) nil)
                      (t :both)))))
      (make-merge-description diff
                              (and sides-texts
                                   (conflict-regions merged (first sides-texts) (second sides-texts)))
                              merged))))

;;; Where things are in the merged text.

(defun merged-places (description)
  "Two values: a function of an offset in the base, in code points, that
gives where that place is in the merged text; and a table from each
change of DESCRIPTION, a merge's, to where it starts there."
  (let ((spans '())
        (anchors (make-hash-table :test 'eq))
        (target 0))
    (dolist (part (description-parts (merge-description-diff description)))
      (let ((length (code-point-length (part-text part)))
            (at (or (part-target-start part) target)))
        (when (part-base-start part)
          (push (list (part-base-start part) length (part-target-start part) at) spans))
        (when (and (part-change part) (not (gethash (part-change part) anchors)))
          (setf (gethash (part-change part) anchors) at))
        (when (part-target-start part)
          (setf target (+ (part-target-start part) length)))))
    (setf spans (coerce (nreverse spans) 'vector))
    (values (lambda (offset)
              (let ((found (find-if (lambda (span)
                                      (destructuring-bind (start length &rest others) span
                                        (declare (ignore others))
                                        (< offset (+ start length))))
                                    spans)))
                (cond ((null found) target)
                      ((and (third found) (>= offset (first found)))
                       (+ (third found) (- offset (first found))))
                      (t (fourth found)))))
            anchors)))

;;; The summary.

(defun merge-summary (description layout)
  "One line that names the definition and the level of the merge
DESCRIPTION and counts its changes by side, those of layout only when
LAYOUT is true, and its conflicts."
  (let ((changes (merge-description-changes description))
        (words '()))
    (loop for (side name) in '((:ours "ours") (:theirs "theirs") (:both "both"))
          for count = (count-if (lambda (change)
                                  (and (eq (change-side change) side)
                                       (not (eq (change-kind change) :layout))))
                                changes)
          do (when (plusp count)
               (push (format nil "~A from ~A" (counted count "change" "changes") name) words)))
    (let ((layouts (count :layout changes :key #'change-kind)))
      (when (and layout (plusp layouts))
        (push (counted layouts "change of layout" "changes of layout") words)))
    (let ((conflicts (length (merge-description-conflicts description))))
      (when (plusp conflicts)
        (push (counted conflicts "conflict" "conflicts") words)))
    (setf words (nreverse words))
    (format nil "Merged~@[ as ~A~] at ~A: ~A."
            (definition-name (merge-description-definition description))
            (level-name (merge-description-level description))
            (cond ((null words) "no changes")
                  ((null (rest words)) (first words))
                  (t (format nil "~{~A~^, ~} and ~A" (butlast words) (car (last words))))))))

;;; The pieces of the text of a merge.

(defun string-at (text offset)
  "The index in TEXT of the code point OFFSET."
  (let ((index 0)
        (length (length text)))
    (dotimes (i offset index)
      (setf index (nth-value 1 (code-point-at text index length))))))

(defun split-piece (piece at)
  "PIECE, (text marks base-start target-start), split AT code points into
its text: two pieces."
  (destructuring-bind (text marks base-start target-start) piece
    (let ((index (string-at text at)))
      (values (list (subseq text 0 index) marks base-start target-start)
              (list (subseq text index) marks (and base-start (+ base-start at))
                    (and target-start (+ target-start at)))))))

(defun with-line-end (text)
  "TEXT with a line feed after it, unless it is empty or ends a line."
  (if (or (zerop (length text))
          (member (char text (1- (length text))) '(#\Linefeed #\Return)))
      text
      (format nil "~A~%" text)))

(defun merge-pieces (description pieces conflict-pieces)
  "PIECES, the pieces of the diff of the merge DESCRIPTION in order, each
(text marks base-start target-start), with each conflict put in its
place: the pieces of the merged text in it, marked as kept, and the
pieces CONFLICT-PIECES gives, a function of a region and those kept
pieces."
  (let ((regions (merge-description-conflicts description))
        (out '())
        (target 0))
    (labels ((emit (piece) (push piece out))
             (place (piece)
               ;; Where PIECE is in the merged text.
               (or (fourth piece) target))
             (finish (region kept)
               (dolist (piece (funcall conflict-pieces region (reverse kept)))
                 (emit piece))))
      (let ((region (pop regions))
            (kept '()))
        (dolist (piece pieces)
          (loop
            (let* ((at (place piece))
                   (length (code-point-length (first piece)))
                   (end (if (fourth piece) (+ at length) at)))
              (cond
                ;; No conflict left, or this piece is before it.
                ((or (null region)
                     (and (fourth piece) (<= end (conflict-region-start region))
                          (< at (conflict-region-start region)))
                     (and (null (fourth piece)) (< at (conflict-region-start region)))
                     (and (null (fourth piece)) (= at (conflict-region-start region))
                          (= (conflict-region-start region) (conflict-region-end region))))
                 (emit piece)
                 (return))
                ;; The piece starts before the conflict and runs into it.
                ((and (fourth piece) (< at (conflict-region-start region)))
                 (multiple-value-bind (before after)
                     (split-piece piece (- (conflict-region-start region) at))
                   (emit before)
                   (setf piece after)))
                ;; The conflict is over: write it, and look at the piece
                ;; again against the next.  (Deleted text where an empty
                ;; conflict is went before it, above.)
                ((>= at (conflict-region-end region))
                 (finish region kept)
                 (setf region (pop regions)
                       kept '()))
                ;; The piece runs past the end of the conflict.
                ((and (fourth piece) (> end (conflict-region-end region)))
                 (multiple-value-bind (inside after)
                     (split-piece piece (- (conflict-region-end region) at))
                   (push inside kept)
                   (setf piece after)))
                (t
                 (push piece kept)
                 (return)))))
          (when (fourth piece)
            (setf target (+ (fourth piece) (code-point-length (first piece))))))
        ;; Conflicts at the end of the text.
        (loop while region
              do (finish region kept)
                 (setf region (pop regions)
                       kept '()))))
    (nreverse out)))

;;; RENDER-MERGE.

(defun side-label (change number)
  "The label of a mark of CHANGE in the text view of a merge: the letter
of its side, after NUMBER, the number of a move, when there is one."
  (let ((letter (side-letter (change-side change))))
    (if number
        (format nil "~D~@[ ~A~]" number letter)
        letter)))

(defun merge-text-pieces (description layout)
  "The pieces of the text view of the merge DESCRIPTION, each (text styles
base-start target-start), the styles outermost first."
  (merge-pieces
   description
   (loop for part in (description-parts (merge-description-diff description))
         for shown = (shown-styles (mapcar (lambda (mark)
                                             (cons (car mark)
                                                   (side-label (cdr mark) (mark-number mark))))
                                           (part-marks part))
                                   layout)
         unless (eq shown :hidden)
           collect (list (part-text part) shown (part-base-start part) (part-target-start part)))
   (lambda (region kept)
     (let* ((n (conflict-region-number region))
            (style (list :conflict)))
       (flet ((line (format) (list (format nil format n) (list style) nil nil)))
         (append (list (line "[?~D kept~%"))
                 (loop for (text styles base-start target-start) in kept
                       collect (list text (cons style styles) base-start target-start))
                 (unless (equal (with-line-end (conflict-region-kept region))
                                (conflict-region-kept region))
                   (list (list (string #\Linefeed) (list style) nil nil)))
                 (list (line "|?~D ours~%"))
                 (let ((ours (with-line-end (conflict-region-ours region))))
                   (and (plusp (length ours)) (list (list ours (list style) nil nil))))
                 (list (line "|?~D theirs~%"))
                 (let ((theirs (with-line-end (conflict-region-theirs region))))
                   (and (plusp (length theirs)) (list (list theirs (list style) nil nil))))
                 (list (line "?~D]~%"))))))))

(defun texts-starts (description)
  "Two values: the line starts of the base and of the merged text of the
merge DESCRIPTION."
  (multiple-value-bind (base merged) (side-texts (description-parts (merge-description-diff description)))
    (values (line-starts base (code-point-offsets base))
            (line-starts merged (code-point-offsets merged)))))

(defun render-merge (base ours theirs &key colour (context 3) layout stream)
  "Merge the sources OURS and THEIRS, each made from the source BASE, as
DESCRIBE-MERGE does, and show the merge as text: to STREAM when it is
given, returning NIL, and as a new string, which is returned, when it is
not.

The first line names the definition and the level and counts the changes
from each side and the conflicts.  Then the base is shown with each
change marked as RENDER-SOURCE-DIFF marks it inline, and the letter of
the side it came from after the mark's start: o for ours, t for theirs, b
for both, as in {+t x+} and {>1 o x>}.  Each conflict is shown in its
place, on lines of their own: [?1 kept, then the lines the merge keeps
there, with their marks, then |?1 ours and our lines, |?1 theirs and
their lines, and ?1].  COLOUR, CONTEXT and LAYOUT are as
RENDER-SOURCE-DIFF takes them; a conflict is yellow in colour.  An error
of type STRUCTURAL-DIFF-TYPE-ERROR is signalled when an argument is of
the wrong type."
  (check-text-options :inline context 5)
  (let ((description (describe-merge base ours theirs)))
    (flet ((render (out)
             (write-merge-text description out colour context layout)))
      (if stream
          (progn (render stream) nil)
          (with-output-to-string (out nil :element-type 'character)
            (render out))))))

(defun write-merge-text (description stream colour context layout)
  (multiple-value-bind (base-starts merged-starts) (texts-starts description)
    (write-line (merge-summary description layout) stream)
    (render-inline (loop for (text styles base-start target-start)
                           in (merge-text-pieces description layout)
                         collect (list text (reverse styles) base-start target-start))
                   stream colour context base-starts merged-starts)))

;;; MERGE-CHANGES.

(defun merge-changes (base ours theirs &key layout)
  "Merge the sources OURS and THEIRS, each made from the source BASE, as
DESCRIBE-MERGE does, and give the changes and the conflicts of the merge
as data: a list of property lists in the order they come in the merged
text.  A change is as SOURCE-CHANGES gives it, with :TARGET in the merged
text, and one more property, :SIDE, :OURS, :THEIRS or :BOTH:

  (:kind kind :base range :target range :group group :level level :record record :side side)

A conflict is

  (:kind :conflict :number n :base nil :target range :kept text :ours text :theirs text)

with the source range of the lines where the merge keeps the base, the
text it keeps there, and our lines and their lines.  Changes of layout
are listed only when LAYOUT is true.  A second value names the definition
and the level: (:definition definition :level level).  An error of type
STRUCTURAL-DIFF-TYPE-ERROR is signalled when a source is of the wrong
type."
  (let* ((description (describe-merge base ours theirs))
         (merged (merge-description-merged description))
         (merged-range (ranger merged))
         (entries '()))
    (multiple-value-bind (place anchors) (merged-places description)
      (declare (ignore place))
      (dolist (change (merge-description-changes description))
        (let ((at (gethash change anchors (length merged))))
          (flet ((add (base target)
                   (push (cons at (list :kind (change-kind change) :base base :target target
                                        :group (change-group change) :level (change-level change)
                                        :record (change-record change) :side (change-side change)))
                         entries)))
            (case (change-kind change)
              (:layout (when layout (add (first (change-base change)) (first (change-target change)))))
              (:delete (dolist (range (change-base change)) (add range nil)))
              (:insert (dolist (range (change-target change)) (add nil range)))
              (t (add (first (change-base change)) (first (change-target change))))))))
      (let ((entries (nreverse entries)))
        ;; Each conflict goes before the first change that starts at or
        ;; after it.
        (dolist (region (merge-description-conflicts description))
          (let ((entry (cons (conflict-region-start region)
                             (list :kind :conflict :number (conflict-region-number region)
                                   :base nil
                                   :target (funcall merged-range (conflict-region-start region)
                                                    (conflict-region-end region))
                                   :kept (conflict-region-kept region)
                                   :ours (conflict-region-ours region)
                                   :theirs (conflict-region-theirs region))))
                (position (position-if (lambda (entry) (>= (car entry) (conflict-region-start region)))
                                       entries)))
            (setf entries (if position
                              (append (subseq entries 0 position) (list entry) (nthcdr position entries))
                              (append entries (list entry))))))
        (values (mapcar #'cdr entries)
                (list :definition (merge-description-definition description)
                      :level (merge-description-level description)))))))

;;; RENDER-MERGE-MARKERS.

(defun render-merge-markers (base ours theirs &key trivia)
  "Merge the sources OURS and THEIRS, each made from the source BASE, as
DESCRIBE-MERGE does, and give the marker tree of the merge: the tree of
the base and the merged text as RENDER-MARKERS makes it, each marker
naming the side its change came from, {+t x} or {<1o x}, under a head
that names the definition and the level, (:MERGE :DEFINITION d :LEVEL l
:TREE tree).  Each conflict is a marker of kind :CONFLICT in place of the
top-level forms whose lines it holds, printed {?1 kept... |ours text
|theirs text}: its parts are the list of the objects of those forms, as
the merge keeps them, then our text and their text.  A conflict whose
lines hold no form, or only forms an earlier conflict holds, keeps no
objects of its own.  The changes of comments and layout show only when
TRIVIA is true.  An error of type STRUCTURAL-DIFF-TYPE-ERROR is signalled
when a source is of the wrong type."
  (let* ((description (describe-merge base ours theirs))
         (diff (merge-description-diff description))
         (table (description-table diff))
         (regions (merge-description-conflicts description)))
    (multiple-value-bind (place) (merged-places description)
      (flet ((span (key)
               ;; Where an element of the root is in the merged text.
               (destructuring-bind (kind thing) key
                 (if (eq kind :node)
                     (let ((range (node-source-range thing)))
                       (and range (list (funcall place (source-range-start range))
                                        (funcall place (source-range-end range)))))
                     (let* ((change (gethash thing table))
                            (targets (and change (change-target change))))
                       (and targets (list (source-range-start (first targets))
                                          (source-range-end (car (last targets))))))))))
        (list :merge
              :definition (merge-description-definition description)
              :level (merge-description-level description)
              :tree (marker-tree
                     diff trivia
                     (and regions
                          (lambda (elements)
                            (let ((markers (make-hash-table :test 'eq))
                                  (placed '())
                                  (at 0))
                              ;; Each element goes in the first conflict
                              ;; whose lines it reaches, or stays as it is.
                              (dolist (element elements)
                                (destructuring-bind (objects . key) element
                                  (destructuring-bind (start end) (or (span key) (list at at))
                                    (setf at end)
                                    (let ((region (find-if (lambda (region)
                                                             (let ((s (conflict-region-start region))
                                                                   (e (conflict-region-end region)))
                                                               (if (= start end)
                                                                   (and (<= s start) (< start e))
                                                                   (and (< start e) (> end s)))))
                                                           regions)))
                                      (if (null region)
                                          (push (list start objects) placed)
                                          (let ((marker (gethash region markers)))
                                            (if marker
                                                (setf (first (marker-parts marker))
                                                      (append (first (marker-parts marker)) objects))
                                                (let ((marker (make-marker
                                                               :conflict (conflict-region-number region)
                                                               (list objects
                                                                     (conflict-region-ours region)
                                                                     (conflict-region-theirs region)))))
                                                  (setf (gethash region markers) marker)
                                                  (push (list start (list marker)) placed)))))))))
                              ;; A conflict no element reached goes where
                              ;; its lines are.
                              (setf placed (nreverse placed))
                              (dolist (region regions)
                                (unless (gethash region markers)
                                  (let ((marker (make-marker :conflict (conflict-region-number region)
                                                             (list '()
                                                                   (conflict-region-ours region)
                                                                   (conflict-region-theirs region))))
                                        (position (position-if (lambda (entry)
                                                                 (> (first entry)
                                                                    (conflict-region-start region)))
                                                               placed)))
                                    (setf placed (if position
                                                     (append (subseq placed 0 position)
                                                             (list (list (conflict-region-start region)
                                                                         (list marker)))
                                                             (nthcdr position placed))
                                                     (append placed
                                                             (list (list (conflict-region-start region)
                                                                         (list marker)))))))))
                              (loop for (nil objects) in placed append objects))))))))))

;;; RENDER-MERGE-HTML.

(defun merge-html-pieces (description layout)
  "The pieces of the HTML of the merge DESCRIPTION, each (text marks
base-start target-start), the marks innermost first."
  (merge-pieces
   description
   (loop for part in (description-parts (merge-description-diff description))
         for marks = (html-marks part layout)
         unless (eq marks :hidden)
           collect (list (part-text part) marks (part-base-start part) (part-target-start part)))
   (lambda (region kept)
     (let ((n (conflict-region-number region)))
       (flet ((label (format part)
                (list (format nil format n) (list (cons :conflict-label (cons region part))
                                                  (cons :conflict-kept region))
                      nil nil)))
         (append (list (label "[?~D kept~%" :kept))
                 (loop for (text marks base-start target-start) in kept
                       collect (list text (append marks (list (cons :conflict-kept region)))
                                     base-start target-start))
                 (unless (equal (with-line-end (conflict-region-kept region))
                                (conflict-region-kept region))
                   (list (list (string #\Linefeed) (list (cons :conflict-kept region)) nil nil)))
                 (list (list (format nil "|?~D ours~%" n)
                             (list (cons :conflict-label (cons region :ours))
                                   (cons :conflict-ours region))
                             nil nil))
                 (let ((ours (with-line-end (conflict-region-ours region))))
                   (and (plusp (length ours))
                        (list (list ours (list (cons :conflict-ours region)) nil nil))))
                 (list (list (format nil "|?~D theirs~%" n)
                             (list (cons :conflict-label (cons region :theirs))
                                   (cons :conflict-theirs region))
                             nil nil))
                 (let ((theirs (with-line-end (conflict-region-theirs region))))
                   (and (plusp (length theirs))
                        (list (list theirs (list (cons :conflict-theirs region)) nil nil))))
                 (list (list (format nil "?~D]~%" n)
                             (list (cons :conflict-label (cons region :end))
                                   (cons :conflict-theirs region))
                             nil nil))))))))

(defun render-merge-html (base ours theirs &key (context 3) layout (page t) (stylesheet t) title
                                                (id-prefix "csd") stream)
  "Merge the sources OURS and THEIRS, each made from the source BASE, as
DESCRIBE-MERGE does, and show the merge as HTML: to STREAM when it is
given, returning NIL, and as a new string, which is returned, when it is
not.  It is the inline view of RENDER-MERGE as RENDER-HTML shows a diff:
PAGE, STYLESHEET, TITLE, ID-PREFIX, CONTEXT and LAYOUT are as it takes
them.  The div has the classes csd-diff, csd-merge and csd-inline, and
its first paragraph is the line RENDER-MERGE starts with.  Each change is
an element as RENDER-HTML makes it, with the attribute data-side, ours,
theirs or both.  Each conflict is three spans, of the classes csd-conflict
and csd-conflict-kept, csd-conflict-ours and csd-conflict-theirs, with
the attribute data-conflict, its number, and the ids <prefix>-x<n>-kept,
-ours and -theirs; each starts with a link, of class csd-conflict-label,
to the next.  All compared text is escaped.  An error of type
STRUCTURAL-DIFF-TYPE-ERROR is signalled when an argument is of the wrong
type."
  (check-html-options :inline context page stylesheet title id-prefix)
  (let ((description (describe-merge base ours theirs)))
    (flet ((render (out)
             (write-merge-html description out context layout page stylesheet title id-prefix)))
      (if stream
          (progn (render stream) nil)
          (with-output-to-string (out nil :element-type 'character)
            (render out))))))

(defun write-merge-html (description stream context layout page stylesheet title id-prefix)
  (let ((*opened* (make-hash-table :test 'equal))
        (*prefix* id-prefix))
    (multiple-value-bind (base-starts merged-starts) (texts-starts description)
      (when page
        (write-page-head stream title stylesheet))
      (write-diff-head stream "csd-diff csd-merge csd-inline" (merge-description-diff description)
                       (merge-summary description layout))
      (html-pieces-inline (merge-html-pieces description layout) stream context
                          base-starts merged-starts)
      (format stream "</div>~%")
      (when page
        (format stream "</body>~%</html>~%")))))

;;; CHECK-MERGE-TARGETS.

(defun check-merge-targets (base ours theirs &key layout (markers #'render-merge-markers)
                                                (text #'render-merge) (ranges #'merge-changes)
                                                (html #'render-merge-html))
  "Check that every output target shows the merge of the sources OURS and
THEIRS, made from the source BASE, as DESCRIBE-MERGE describes it: that
the marker tree, the text view, the ranges and the HTML each name the
definition and the level; that each change shows on each of them as its
kind with its side, its layout only when LAYOUT is true; and that each
conflict shows on each of them with its number, our lines and their
lines.  The targets are made by MARKERS, TEXT, RANGES and HTML, which
take the arguments of RENDER-MERGE-MARKERS, RENDER-MERGE, MERGE-CHANGES
and RENDER-MERGE-HTML and are those functions unless given.  The result
is a list of what failed, each a property list (:target target :change
number :conflict number :problem problem), with the problem :HEAD,
:MISSING or :EXTRA, or NIL when nothing did.  An error of type
STRUCTURAL-DIFF-TYPE-ERROR is signalled when a source is of the wrong
type."
  (let* ((description (describe-merge base ours theirs))
         (definition (merge-description-definition description))
         (level (merge-description-level description))
         (summary (merge-summary description layout))
         (regions (merge-description-conflicts description))
         (tree (funcall markers base ours theirs :trivia t))
         (view (funcall text base ours theirs :context nil :layout layout))
         (head (subseq view 0 (position #\Newline view)))
         (body (subseq view (min (length view) (1+ (length head)))))
         (listed (multiple-value-list (funcall ranges base ours theirs :layout layout)))
         (page (funcall html base ours theirs :page nil :context nil :layout layout))
         (elements (html-elements page))
         (shown '())
         (expected '())
         (conflict-markers '())
         (problems '()))
    (flet ((problem (target problem &key change conflict)
             (push (list :target target :change change :conflict conflict :problem problem)
                   problems)))
      ;; The head of each names the definition and the level.
      (unless (equal (ldiff tree (nthcdr 5 tree)) (list :merge :definition definition :level level))
        (problem :marker-tree :head))
      (unless (string= head summary)
        (problem :text :head))
      (unless (equal (second listed) (list :definition definition :level level))
        (problem :ranges :head))
      (unless (search (with-output-to-string (out nil :element-type 'character)
                        (format out "data-level=\"~A\">~%<p class=\"csd-head\">" (attribute-text level))
                        (write-escaped summary out))
                      page)
        (problem :html :head))
      ;; Each change shows as its kind, with its side.
      (dolist (part (description-parts (merge-description-diff description)))
        (let ((marks (html-marks part layout)))
          (unless (eq marks :hidden)
            (dolist (mark marks)
              (pushnew mark expected :test #'equal)))))
      (walk-markers tree (lambda (marker)
                           (if (eq (marker-kind marker) :conflict)
                               (push marker conflict-markers)
                               (push (cons (marker-kind marker) (marker-side marker)) shown))))
      (dolist (change (remove-if (lambda (change) (and (eq (change-kind change) :layout) (not layout)))
                                 (merge-description-changes description)))
        (let ((number (change-number change)))
          (when (and (change-edits change)
                     (not (every (lambda (kind) (member (cons kind (change-side change)) shown
                                                        :test #'equal))
                                 (if (eq (change-kind change) :move)
                                     '(:move-from :move-to)
                                     (list (change-kind change))))))
            (problem :marker-tree :missing :change number))
          (unless (find-if (lambda (entry)
                             (and (eq (getf entry :kind) (change-kind change))
                                  (equal (getf entry :group) (change-group change))
                                  (eql (getf entry :level) (change-level change))
                                  (eq (getf entry :side) (change-side change))))
                           (first listed))
            (problem :ranges :missing :change number))
          (unless (or (eq (change-kind change) :layout)
                      (find-if (lambda (element) (eql (second element) number)) elements))
            (problem :html :missing :change number))
          (loop for (mark . owner) in expected
                when (eq owner change)
                  do (unless (search (open-mark (cons (case mark
                                                        (:layout-old :delete)
                                                        (:layout-new :insert)
                                                        (t mark))
                                                      (side-label change
                                                                  (and (member mark '(:move-from :move-to))
                                                                       (second (change-group change)))))
                                                nil)
                                     body)
                       (problem :text :missing :change number)
                       (return)))))
      ;; Each conflict shows with its number and both sides' lines.
      (dolist (region regions)
        (let ((n (conflict-region-number region)))
          (unless (find-if (lambda (marker)
                             (and (eql (marker-number marker) n)
                                  (equal (second (marker-parts marker)) (conflict-region-ours region))
                                  (equal (third (marker-parts marker)) (conflict-region-theirs region))))
                           conflict-markers)
            (problem :marker-tree :missing :conflict n))
          (unless (and (search (format nil "[?~D kept~%" n) body)
                       (search (format nil "|?~D ours~%~A" n (with-line-end (conflict-region-ours region)))
                               body)
                       (search (format nil "|?~D theirs~%~A?~D]" n
                                       (with-line-end (conflict-region-theirs region)) n)
                               body))
            (problem :text :missing :conflict n))
          (unless (find-if (lambda (entry)
                             (and (eq (getf entry :kind) :conflict)
                                  (eql (getf entry :number) n)
                                  (equal (getf entry :ours) (conflict-region-ours region))
                                  (equal (getf entry :theirs) (conflict-region-theirs region))))
                           (first listed))
            (problem :ranges :missing :conflict n))
          (unless (every (lambda (part)
                           (search (format nil " id=\"csd-x~D-~A\" data-conflict=\"~D\"" n part n) page))
                         '("kept" "ours" "theirs"))
            (problem :html :missing :conflict n))))
      (when (> (length conflict-markers) (length regions))
        (problem :marker-tree :extra))
      (when (> (count :conflict (first listed) :key (lambda (entry) (getf entry :kind)))
               (length regions))
        (problem :ranges :extra)))
    (nreverse problems)))

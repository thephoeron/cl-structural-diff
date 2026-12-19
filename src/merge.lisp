;;;; src/merge.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Three-way merge.  Two edit scripts made from one base are merged by
;;;; taking every edit that the other side doesn't conflict with, as
;;;; chosen on 2026-12-19 (D4 in notes/BUILD-PLAN.md):
;;;;
;;;;   - an edit both sides made the same way is taken once;
;;;;   - edits of the two sides that conflict make one conflict, and so
;;;;     do the edits that go with them on each side;
;;;;   - every other edit is taken.
;;;;
;;;; Two edits of different sides conflict when
;;;;
;;;;   - both act on the same node, except a move of a node and new
;;;;     trivia for it;
;;;;   - one acts on, or lands at, a node under one the other deletes or
;;;;     replaces, with no node moved out in between (a move out of a node
;;;;     the other side deletes conflicts too);
;;;;   - both land in the same gap and the two sides don't land the same
;;;;     things there in the same order, because the order can't be known;
;;;;   - each is a move that lands inside the node the other moves.
;;;;
;;;; On one side, a move that lands in a node the same side inserts goes
;;;; with that insert; a move out of a node the same side deletes goes
;;;; with the delete, as the parts of an unwrap do; an edit under a node
;;;; the same side moves goes with that move when the other side deletes
;;;; or replaces a node above it; and new layout for a node goes with
;;;; what the same side takes away or lands just before the node.  When
;;;; one of them is in a conflict, the others are too.
;;;;
;;;; Each conflict signals MERGE-CONFLICT, which is not an error, with
;;;; four restarts: TAKE-OURS, TAKE-THEIRS, TAKE-BASE and, for two sides
;;;; that only land in the same gap, TAKE-BOTH.  A conflict that no handler
;;;; resolves is kept: the merged script leaves the base as it is there,
;;;; and the conflict is returned.  When the edits taken still don't apply
;;;; together, which three moves or more can bring about, one conflict of
;;;; kind :WHOLE holds every edit that is not shared.
;;;;
;;;; MERGE-SOURCE writes a conflict that is kept into the text with git's
;;;; markers, on lines of their own, and merges with lines where the
;;;; structure can't help: two changes to a form the reader kept as opaque
;;;; text or to a form over the node budget.  The merge of lines is diff3's
;;;; (MERGE-LINES), on the diff of lines the git command uses.

(in-package #:cl-structural-diff/merge)

;;; Conflicts.

(defstruct (conflict (:constructor make-conflict (kind ours theirs))
                     (:copier nil) (:predicate nil))
  "A conflict of a merge.  KIND is :OVERLAP when edits of the two sides act
on the same nodes, :SAME-GAP when they only land in the same gap, and
:WHOLE when the edits that don't conflict still don't apply together.
OURS and THEIRS are the edits of each side that conflict, as they apply
with the merged script."
  kind ours theirs)

(setf (documentation 'conflict-kind 'function)
      "The kind of a CONFLICT: :OVERLAP, :SAME-GAP or :WHOLE."
      (documentation 'conflict-ours 'function)
      "Our edits that a CONFLICT holds, as they apply with the merged script."
      (documentation 'conflict-theirs 'function)
      "Their edits that a CONFLICT holds, as they apply with the merged
script.")

(defun take-ours (&optional condition)
  "Resolve the merge conflict being handled by taking our side's edits.
Returns NIL when no such restart is active."
  (let ((restart (find-restart 'take-ours condition)))
    (when restart (invoke-restart restart))))

(defun take-theirs (&optional condition)
  "Resolve the merge conflict being handled by taking their side's edits.
Returns NIL when no such restart is active."
  (let ((restart (find-restart 'take-theirs condition)))
    (when restart (invoke-restart restart))))

(defun take-base (&optional condition)
  "Resolve the merge conflict being handled by taking neither side's
edits, so that the base stays as it is there.  Returns NIL when no such
restart is active."
  (let ((restart (find-restart 'take-base condition)))
    (when restart (invoke-restart restart))))

(defun take-both (&optional (first :ours) condition)
  "Resolve the merge conflict being handled, of kind :SAME-GAP, by taking
both sides' edits, with FIRST's (:OURS or :THEIRS) landing first.
Returns NIL when no such restart is active."
  (let ((restart (find-restart 'take-both condition)))
    (when restart (invoke-restart restart first))))

;;; Trees and edits that are the same.

(defun same-tree-p (a b)
  "True if the trees A and B are the same, trivia included."
  (and (eq (node-kind a) (node-kind b))
       (label-equal (node-label a) (node-label b))
       (equal (node-trivia a) (node-trivia b))
       (= (length (node-children a)) (length (node-children b)))
       (every #'same-tree-p (node-children a) (node-children b))))

(defun same-edit-p (a b)
  "True if the edit A of our side and the edit B of theirs do the same.
They are edits that land in one gap, or that don't land, so their places
are the same or both NIL."
  (and (eq (edit-kind a) (edit-kind b))
       (equal (edit-path a) (edit-path b))
       (let ((ta (edit-tree a))
             (tb (edit-tree b)))
         (if (eq (edit-kind a) :trivia)
             (equal ta tb)
             (or (and (null ta) (null tb))
                 (and ta tb (same-tree-p ta tb)))))))

(defun landing-key (edit mapping)
  "The gap EDIT lands in, as a key: (:at path gap), or (:in insert path
gap) with the insert as our side has it.  NIL when EDIT doesn't land."
  (let ((place (edit-place edit)))
    (when (member (edit-kind edit) '(:insert :move))
      (if (eq (first place) :at)
          place
          (list* :in (gethash (second place) mapping (second place)) (cddr place))))))

(defun ancestors (path)
  "PATH and every path above it, nearest first."
  (loop for tail = (reverse path) then (rest tail)
        collect (reverse tail)
        while tail))

;;; Units, joined as one side's edits go together, and groups of units
;;; that conflict.

(defun find-root (parents edit)
  (let ((parent (gethash edit parents)))
    (if (or (null parent) (eq parent edit))
        edit
        (setf (gethash edit parents) (find-root parents parent)))))

(defun join (parents a b)
  (let ((ra (find-root parents a))
        (rb (find-root parents b)))
    (unless (eq ra rb)
      (setf (gethash ra parents) rb))))

;;; MERGE-SCRIPTS.

(defun share (ours theirs)
  "Find the edits both sides made.  Three values: a table of their edits
that are shared, with the edit of ours that is the same; a table of
their inserts mapped to ours; and a table of our edits that are shared."
  (let ((shared (make-hash-table :test 'eq))
        (ours-shared (make-hash-table :test 'eq))
        (mapping (make-hash-table :test 'eq)))
    (labels ((mark (a b)
               (setf (gethash b shared) a
                     (gethash a ours-shared) t)
               (when (eq (edit-kind a) :insert)
                 (setf (gethash b mapping) a)))
             (landings (edits key)
               (remove-if-not (lambda (edit) (equal (landing-key edit mapping) key)) edits))
             (share-gaps (prefix)
               ;; Gaps whose key starts with PREFIX: shared when both sides
               ;; land the same edits there, in the same order.
               (let ((keys (remove-duplicates
                            (loop for edit in ours
                                  for key = (landing-key edit mapping)
                                  when (and key (eq (first key) prefix))
                                    collect key)
                            :test #'equal)))
                 (dolist (key keys)
                   (let ((as (landings ours key))
                         (bs (landings theirs key)))
                     (when (and (= (length as) (length bs))
                                (every #'same-edit-p as bs))
                       (mapc #'mark as bs)))))))
      ;; The inserts and moves that land in gaps of the base first, so that
      ;; the inserts can be mapped before the moves into them are looked at.
      (share-gaps :at)
      (share-gaps :in)
      ;; Then the edits that don't land: delete, replace, trivia.  A move
      ;; is shared only with its gap.
      (dolist (b theirs)
        (unless (member (edit-kind b) '(:insert :move))
          (let ((a (find-if (lambda (a) (and (not (gethash a ours-shared))
                                             (same-edit-p a b)))
                            ours)))
            (when a (mark a b))))))
    (values shared mapping ours-shared)))

(defun mapped-copy (edit mapping)
  "EDIT of their side, or a copy that lands in our insert where it lands in
one of theirs that is shared."
  (let ((place (edit-place edit)))
    (if (and place (eq (first place) :in) (gethash (second place) mapping))
        (make-edit (edit-kind edit) (edit-path edit)
                   (list* :in (gethash (second place) mapping) (cddr place))
                   (edit-tree edit) (edit-shape edit) (edit-provenance edit))
        edit)))

(defun conflicts-between (xs ys shared sides mapping parents)
  "Join, in PARENTS, the edits of XS that go with others of the same side,
and find what conflicts.  Two values: the pairs of an edit of XS and one
of YS that conflict, each with :OVERLAP or :SAME-GAP; and the pairs of a
:TRIVIA edit of XS and an edit of YS that act on its node, or on a node
above it, in another way, to which the change of layout gives way.
SHARED are the edits both sides made, and SIDES maps every edit to
:OURS, :THEIRS or :SHARED."
  (let ((removed (make-hash-table :test 'equal))
        (pairs '())
        (yields '()))
    ;; What is taken away, by path.
    (dolist (edit (append xs ys shared))
      (unless (member (edit-kind edit) '(:insert :trivia))
        (push edit (gethash (edit-path edit) removed))))
    (labels ((other-side-p (other edit)
               (let ((side (gethash other sides)))
                 (and (not (eq side :shared)) (not (eq side (gethash edit sides))))))
             (clash (edit other)
               ;; New layout gives way to anything else; two new layouts conflict.
               (if (and (eq (edit-kind edit) :trivia) (not (eq (edit-kind other) :trivia)))
                   (push (cons edit other) yields)
                   (unless (and (eq (edit-kind other) :trivia) (not (eq (edit-kind edit) :trivia)))
                     (push (list edit other :overlap) pairs))))
             (walk (edit start inclusive)
               ;; Walk up from START, the path of a node, as prepare does:
               ;; stop at a node that moves, and conflict with a node the
               ;; other side deletes or replaces.
               (loop for path in (if inclusive (ancestors start) (rest (ancestors start)))
                     do (let ((move nil))
                          (dolist (other (gethash path removed))
                            (cond ((eq (edit-kind other) :move) (setf move other))
                                  ((other-side-p other edit) (clash edit other))
                                  ;; Only a move is under what its own side
                                  ;; deletes, and it goes with the delete.
                                  ((eq (gethash other sides) (gethash edit sides))
                                   (join parents edit other))))
                          (when move
                            ;; An edit under a node its own side moves goes
                            ;; with the move when the other side deletes or
                            ;; replaces what is above it: without the move,
                            ;; the edit would be lost with it.
                            (when (and (eq (gethash move sides) (gethash edit sides))
                                       (loop for above in (rest (ancestors path))
                                             thereis (some (lambda (other)
                                                             (and (member (edit-kind other)
                                                                          '(:delete :replace))
                                                                  (other-side-p other edit)))
                                                           (gethash above removed))))
                              (join parents edit move))
                            (return))))))
      (dolist (edit xs)
        (let ((kind (edit-kind edit))
              (place (edit-place edit)))
          ;; A move into our own insert goes with the insert.
          (when (and place (eq (first place) :in) (gethash (second place) sides))
            (join parents edit (second place)))
          ;; New layout for a node goes with what takes away the node just
          ;; before it, or lands just before it: the white space between
          ;; the two changed with them.
          (when (and (eq kind :trivia) (edit-path edit))
            (let* ((path (edit-path edit))
                   (parent (butlast path))
                   (index (car (last path))))
              (dolist (other xs)
                (when (or (and (member (edit-kind other) '(:delete :move))
                               (plusp index)
                               (equal (edit-path other) (append parent (list (1- index)))))
                          (equal (edit-place other) (list :at parent index)))
                  (join parents edit other)))))
          (unless (eq kind :insert)
            (let ((source (edit-path edit)))
              ;; The same node: a conflict, but for a move and new layout.
              (dolist (other (append (gethash source removed)
                                     (remove-if-not (lambda (y) (and (eq (edit-kind y) :trivia)
                                                                     (equal (edit-path y) source)))
                                                    ys)))
                (when (and (other-side-p other edit)
                           (not (and (member kind '(:trivia :move))
                                     (member (edit-kind other) '(:trivia :move))
                                     (not (eq kind (edit-kind other))))))
                  (clash edit other)))
              (walk edit source (eq kind :trivia))))
          (when (member kind '(:insert :move))
            (let ((landing (edit-landing edit)))
              (walk edit landing t)
              (let ((key (landing-key edit mapping)))
                (dolist (other ys)
                  (when (equal (landing-key other mapping) key)
                    (push (list edit other :same-gap) pairs))))
              ;; Two moves, each landing inside what the other moves.
              (when (eq kind :move)
                (dolist (other ys)
                  (when (and (eq (edit-kind other) :move)
                             (under-p (edit-path other) landing)
                             (under-p (edit-path edit) (edit-landing other)))
                    (push (list edit other :overlap) pairs)))))))))
    (values pairs yields)))

(defun assemble (ours theirs chosen first)
  "The merged list of edits: those of OURS and THEIRS (their side mapped)
that are in the list CHOSEN, in an order that lands each gap's edits as
the side that lands there has them.  FIRST maps a gap's key to :THEIRS
when both sides land there and theirs come first."
  (let ((wanted (make-hash-table :test 'eq))
        (landed (make-hash-table :test 'equal))
        (none (make-hash-table :test 'eq))
        (others '())
        (keys '()))
    (dolist (edit chosen)
      (setf (gethash edit wanted) t))
    (dolist (side (list ours theirs))
      (dolist (edit side)
        (when (eq (gethash edit wanted) t)
          (setf (gethash edit wanted) :done)
          (let ((key (landing-key edit none)))
            (if key
                (progn
                  (unless (gethash key landed) (push key keys))
                  (push edit (gethash key landed)))
                (push edit others))))))
    (let ((result (reverse others)))
      (dolist (key (reverse keys) result)
        (let* ((edits (reverse (gethash key landed)))
               (from-ours (remove-if-not (lambda (edit) (member edit ours)) edits))
               (from-theirs (remove-if (lambda (edit) (member edit ours)) edits)))
          (setf result (append result
                               (if (eq (gethash key first) :theirs)
                                   (append from-theirs from-ours)
                                   (append from-ours from-theirs)))))))))

(defun signal-conflict (conflict)
  "Signal MERGE-CONFLICT for CONFLICT, with its restarts.  Returns how it
was resolved: :OURS, :THEIRS, :BASE, (:BOTH first) or NIL, kept."
  (let ((condition (make-condition 'merge-conflict :conflict conflict)))
    (restart-case (progn (signal condition) nil)
      ;; Each body is a form after the options, so a keyword alone would
      ;; be read as one more option.
      (take-ours ()
        :report "Take our side's edits."
        (values :ours))
      (take-theirs ()
        :report "Take their side's edits."
        (values :theirs))
      (take-base ()
        :report "Take neither side's edits: keep the base."
        (values :base))
      (take-both (&optional (first :ours))
        :report "Take both sides' edits."
        :test (lambda (c) (declare (ignore c)) (eq (conflict-kind conflict) :same-gap))
        (unless (member first '(:ours :theirs))
          (error 'structural-diff-type-error :datum first :expected-type '(member :ours :theirs)))
        (list :both first))
      (use-edits (edits)
        ;; MERGE-SOURCE's own: a merge of lines to put in the conflict's place.
        (list :edits edits)))))

(defun trivia-comments (trivia)
  "The comments in TRIVIA, a property list of lists of pieces, in order."
  (loop for (nil pieces) on trivia by #'cddr
        append (remove-if-not (lambda (piece) (member (first piece) '(:comment :block-comment)))
                              pieces)))

(defun merge-edits (base ours theirs)
  "MERGE-SCRIPTS, with three more values: the lists of edits that make the
merged tree with our side's edits, and with theirs, where a conflict is
kept, and a table from each edit of the merged script to the side it came
from: :OURS, :THEIRS, or :BOTH for an edit both sides made and for a merge
of lines put in a conflict's place."
  (let ((ours (edit-list ours))
        (theirs (edit-list theirs)))
    (apply-edits base ours)
    (apply-edits base theirs)
    (multiple-value-bind (shared mapping ours-shared) (share ours theirs)
      (let* ((theirs (loop for edit in theirs
                           collect (or (gethash edit shared) (mapped-copy edit mapping))))
             (sides (make-hash-table :test 'eq))
             (parents (make-hash-table :test 'eq))
             (first-side (make-hash-table :test 'equal))
             (kept '())
             (taken '()))
        (dolist (edit ours)
          (setf (gethash edit sides) (if (gethash edit ours-shared) :shared :ours)))
        (dolist (edit theirs)
          (unless (gethash edit sides)
            (setf (gethash edit sides) :theirs)))
        (let* ((both (remove-if-not (lambda (e) (eq (gethash e sides) :shared)) ours))
               (ours-only (remove-if-not (lambda (e) (eq (gethash e sides) :ours)) ours))
               (theirs-only (remove-if-not (lambda (e) (eq (gethash e sides) :theirs)) theirs))
               (pairs '())
               (substitute (make-hash-table :test 'eq))
               (kinds (make-hash-table :test 'eq))
               (groups (make-hash-table :test 'eq))
               (order '()))
          (multiple-value-bind (ours-pairs ours-yields)
              (conflicts-between ours-only theirs-only both sides mapping parents)
            (multiple-value-bind (theirs-pairs theirs-yields)
                (conflicts-between theirs-only ours-only both sides mapping parents)
              (setf pairs (append ours-pairs theirs-pairs))
              ;; New layout gives way.  When the other side replaces the
              ;; node and keeps its layout, the replacement takes the new
              ;; layout; otherwise the new layout is dropped.  But a comment
              ;; that is new or changed is not dropped: where it would be
              ;; lost, it conflicts.
              (let ((conflicting '()))
                (dolist (yield (append ours-yields theirs-yields))
                  (destructuring-bind (trivia . other) yield
                    (let ((keeps (and (eq (edit-kind other) :replace)
                                      (equal (edit-path other) (edit-path trivia))
                                      (equal (node-trivia (edit-tree other))
                                             (node-trivia (node-at base (edit-path other)))))))
                      (cond ((not keeps)
                             (when (set-difference (trivia-comments (edit-tree trivia))
                                                   (trivia-comments
                                                    (node-trivia (node-at base (edit-path trivia))))
                                                   :test #'equal)
                               (push (list trivia other :overlap) pairs)
                               (push trivia conflicting)))
                            ((not (gethash other substitute))
                             (let ((tree (edit-tree other)))
                               (setf (gethash other substitute)
                                     (make-edit :replace (edit-path other) nil
                                                (make-node (node-kind tree)
                                                           :label (node-label tree)
                                                           :label-test (node-label-test tree)
                                                           :source-range (node-source-range tree)
                                                           :trivia (edit-tree trivia)
                                                           :children (coerce (node-children tree) 'list))
                                                (edit-shape other) (edit-provenance other)))))))))
                ;; No pair holds new layout that gives way: two new layouts
                ;; of one node conflict only where neither side takes the
                ;; node away.
                (dolist (yield (append ours-yields theirs-yields))
                  (unless (member (car yield) conflicting)
                    (setf ours-only (remove (car yield) ours-only)
                          theirs-only (remove (car yield) theirs-only)))))))
          (dolist (pair pairs)
            (join parents (first pair) (second pair)))
          (dolist (pair pairs)
            (let ((root (find-root parents (first pair))))
              (when (or (eq (third pair) :overlap) (not (gethash root kinds)))
                (setf (gethash root kinds) (third pair)))))
          (dolist (edit (append ours-only theirs-only))
            (let ((root (find-root parents edit)))
              (unless (gethash root groups) (push root order))
              (push edit (gethash root groups))))
          ;; Each group of edits not shared is a conflict when it holds
          ;; both sides, and is taken otherwise.
          (dolist (root (nreverse order))
            (let* ((edits (reverse (gethash root groups)))
                   (mine (remove-if-not (lambda (e) (eq (gethash e sides) :ours)) edits))
                   (yours (remove-if-not (lambda (e) (eq (gethash e sides) :theirs)) edits)))
              (if (and mine yours)
                  (let* ((conflict (make-conflict (gethash root kinds) mine yours))
                         (resolution (signal-conflict conflict)))
                    (case (if (consp resolution) (first resolution) resolution)
                      (:ours (setf taken (append taken mine)))
                      (:theirs (setf taken (append taken yours)))
                      (:base)
                      (:both
                       (setf taken (append taken mine yours))
                       (when (eq (second resolution) :theirs)
                         (dolist (e yours)
                           (setf (gethash (landing-key e mapping) first-side) :theirs))))
                      (:edits
                       (setf taken (append taken (second resolution))
                             ours (append ours (second resolution))))
                      (t (push conflict kept))))
                  (setf taken (append taken edits)))))
          (flet ((version (extra &optional (shared both))
                   (mapcar (lambda (edit) (gethash edit substitute edit))
                           (assemble ours theirs (append shared taken extra) first-side)))
                 (side-table (edits)
                   ;; Each edit of EDITS, or the replace put in its place,
                   ;; with the side it came from.
                   (let ((table (make-hash-table :test 'eq)))
                     (dolist (edit edits table)
                       (let ((side (case (gethash edit sides)
                                     (:ours :ours)
                                     (:theirs :theirs)
                                     (t :both))))
                         (setf (gethash edit table) side
                               (gethash (gethash edit substitute edit) table) side)))))
                 (gone-layout (edits shared)
                   ;; The edit of SHARED, layout, that EDITS take the node
                   ;; of away, or NIL.
                   (handler-case (progn (apply-edits base edits) nil)
                     (edit-error (condition)
                       (let ((edit (edit-error-edit condition)))
                         (and edit
                              (eq (edit-error-reason condition) :inside-removed)
                              (eq (edit-kind edit) :trivia)
                              (find-if (lambda (shared)
                                         (and (eq (edit-kind shared) :trivia)
                                              (equal (edit-path shared) (edit-path edit))))
                                       shared)))))))
            (let* ((common
                     ;; Layout both sides gave a node gives way too, when
                     ;; the merge takes the node away because the moves
                     ;; that kept it are in a conflict.  Each side's
                     ;; version keeps it.
                     (let ((common both))
                       (loop for gone = (gone-layout (version '() common) common)
                             while gone
                             do (setf common (remove gone common)))
                       common))
                   (merged (version '() common)))
              (if (handler-case (progn (apply-edits base merged) t)
                    (edit-error () nil))
                  (let ((kept (nreverse kept)))
                    (values (make-edit-script merged '())
                            kept
                            (version (mapcan (lambda (c) (copy-list (conflict-ours c))) kept))
                            (version (mapcan (lambda (c) (copy-list (conflict-theirs c))) kept))
                            (side-table (append ours theirs taken))))
                  ;; The edits taken don't apply together.
                  (let* ((conflict (make-conflict :whole ours-only theirs-only))
                         (resolution (signal-conflict conflict))
                         (none (make-hash-table :test 'equal)))
                    (flet ((with (extra) (assemble ours theirs (append both extra) none)))
                      (values (make-edit-script (with (case resolution
                                                        (:ours ours-only)
                                                        (:theirs theirs-only)
                                                        (t '())))
                                                '())
                              (if resolution '() (list conflict))
                              (with ours-only)
                              (with theirs-only)
                              (side-table (append ours theirs)))))))))))))

(defun merge-scripts (base ours theirs)
  "Merge OURS and THEIRS, two edit scripts or lists of edits against the
tree whose root is the node BASE.  Two values: the merged edit script,
which applies to BASE, and the list of the conflicts no handler resolved.

An edit both sides made the same way is taken once.  Edits of the two
sides that conflict, with the edits that go with them on each side, make
a conflict: both act on one node (but for a move and new trivia), one
acts on or lands under what the other deletes or replaces, both land in
one gap and don't land the same there, or two moves land in each other.
For each conflict MERGE-CONFLICT is signalled, with the restarts
TAKE-OURS, TAKE-THEIRS, TAKE-BASE and, for a conflict of kind :SAME-GAP,
TAKE-BOTH.  A conflict that no handler resolves keeps the base there, and
is returned.  Every other edit is taken.  When the edits taken still don't
apply together, one conflict of kind :WHOLE, with every edit not shared,
is signalled after the others, and only TAKE-OURS, TAKE-THEIRS and
TAKE-BASE decide it.  An error of type EDIT-ERROR is signalled when a
script doesn't fit BASE."
  (multiple-value-bind (script conflicts) (merge-edits base ours theirs)
    (values script conflicts)))

;;; MERGE-TREES.

(defun merge-trees (base ours theirs &rest keys &key &allow-other-keys)
  "Merge the trees whose roots are the nodes OURS and THEIRS, each made
from the tree whose root is the node BASE: diff BASE with each, with
KEYS passed on to DIFF, and merge the two scripts with MERGE-SCRIPTS.
Two values: the merged tree, and the list of the conflicts no handler
resolved, where the merged tree keeps the base."
  (multiple-value-bind (script conflicts)
      (merge-scripts base (apply #'diff base ours keys) (apply #'diff base theirs keys))
    (values (apply-edits base script) conflicts)))

;;; Lines, and the merge of lines.

(defconstant +line-diff-cells+ 4000000
  "The most cells the table of the line diff may have.  Past it the lines
that differ are shown deleted and inserted whole.")

(defun text-lines (text)
  "The lines of TEXT, a vector of strings, each with its line feed but the
last when TEXT does not end with one."
  (let ((lines '())
        (start 0))
    (loop for index = (position #\Linefeed text :start start)
          while index
          do (push (subseq text start (1+ index)) lines)
             (setf start (1+ index)))
    (when (< start (length text))
      (push (subseq text start) lines))
    (coerce (nreverse lines) 'vector)))

(defun line-operations (xs ys)
  "The lines of the vectors XS and YS as a vector of operations (kind x y):
:KEEP with the indexes of a line in both, :DELETE with one of XS and
:INSERT with one of YS, in the order of a longest common subsequence."
  (let* ((n (length xs))
         (m (length ys))
         (head (or (mismatch xs ys :test #'string=) n))
         (tail (let ((k 0))
                 (loop while (and (< k (- n head)) (< k (- m head))
                                  (string= (aref xs (- n k 1)) (aref ys (- m k 1))))
                       do (incf k))
                 k))
         (n1 (- n head tail))
         (m1 (- m head tail))
         (operations '()))
    (dotimes (i head)
      (push (list :keep i i) operations))
    (if (> (* (1+ n1) (1+ m1)) +line-diff-cells+)
        (progn
          (dotimes (i n1) (push (list :delete (+ head i) nil) operations))
          (dotimes (j m1) (push (list :insert nil (+ head j)) operations)))
        (let ((table (make-array (list (1+ n1) (1+ m1)) :initial-element 0)))
          (loop for i from (1- n1) downto 0
                do (loop for j from (1- m1) downto 0
                         do (setf (aref table i j)
                                  (if (string= (aref xs (+ head i)) (aref ys (+ head j)))
                                      (1+ (aref table (1+ i) (1+ j)))
                                      (max (aref table (1+ i) j) (aref table i (1+ j)))))))
          (let ((i 0) (j 0))
            (loop while (or (< i n1) (< j m1))
                  do (cond ((and (< i n1) (< j m1)
                                 (string= (aref xs (+ head i)) (aref ys (+ head j))))
                            (push (list :keep (+ head i) (+ head j)) operations)
                            (incf i)
                            (incf j))
                           ((and (< i n1) (or (= j m1) (>= (aref table (1+ i) j)
                                                           (aref table i (1+ j)))))
                            (push (list :delete (+ head i) nil) operations)
                            (incf i))
                           (t
                            (push (list :insert nil (+ head j)) operations)
                            (incf j)))))))
    (dotimes (k tail)
      (push (list :keep (+ head n1 k) (+ head m1 k)) operations))
    (coerce (nreverse operations) 'vector)))

(defun kept-lines (xs ys)
  "A vector, for each line of XS, of the index of the same line in YS in a
longest common subsequence, or NIL."
  (let ((kept (make-array (length xs) :initial-element nil)))
    (loop for (kind x y) across (line-operations xs ys)
          when (eq kind :keep)
            do (setf (aref kept x) y))
    kept))

(defun merge-lines (base ours theirs &key (resolve t))
  "The merge of three vectors of lines as diff3 makes it: a list of chunks,
(:STABLE lines) for lines all three keep, and (:CHANGED base ours theirs)
for the lines where a side differs.  With RESOLVE, a changed chunk that
only one side changed, or that both changed the same way, is made stable
with that side's lines; what remains changed is a conflict."
  (let ((in-ours (kept-lines base ours))
        (in-theirs (kept-lines base theirs))
        (i 0) (j 0) (k 0)
        (n (length base))
        (chunks '()))
    (flet ((lines (vector start end) (coerce (subseq vector start end) 'list)))
      (loop
        (let ((run 0))
          (loop while (and (< (+ i run) n)
                           (eql (aref in-ours (+ i run)) (+ j run))
                           (eql (aref in-theirs (+ i run)) (+ k run)))
                do (incf run))
          (when (plusp run)
            (push (list :stable (lines base i (+ i run))) chunks)
            (incf i run) (incf j run) (incf k run)))
        (when (and (= i n) (= j (length ours)) (= k (length theirs)))
          (return))
        (let* ((next (loop for x from i below n
                           when (and (aref in-ours x) (aref in-theirs x)) return x
                           finally (return n)))
               (j2 (if (< next n) (aref in-ours next) (length ours)))
               (k2 (if (< next n) (aref in-theirs next) (length theirs)))
               (b (lines base i next))
               (o (lines ours j j2))
               (r (lines theirs k k2)))
          (push (cond ((not resolve) (list :changed b o r))
                      ((equal o r) (list :stable o))
                      ((equal b o) (list :stable r))
                      ((equal b r) (list :stable o))
                      (t (list :changed b o r)))
                chunks)
          (setf i next j j2 k k2))))
    (nreverse chunks)))

(defun write-merged (chunks stream &key (style :merge) (marker-size 7)
                                         (ours-label "ours") (base-label "base")
                                         (theirs-label "theirs"))
  "Write CHUNKS of MERGE-LINES to STREAM, each changed chunk between git's
markers, with the base's lines too when STYLE is :DIFF3.  Returns how many
chunks were changed."
  (let ((count 0))
    (flet ((marker (char label)
             (write-string (make-string marker-size :initial-element char :element-type 'character) stream)
             (when (and label (plusp (length label)))
               (write-char #\Space stream)
               (write-string label stream))
             (terpri stream))
           (put (lines)
             (dolist (line lines)
               (write-string line stream))
             (let ((last (car (last lines))))
               (when (and last (or (zerop (length last))
                                   (char/= (char last (1- (length last))) #\Linefeed)))
                 (terpri stream)))))
      (dolist (chunk chunks)
        (if (eq (first chunk) :stable)
            (dolist (line (second chunk)) (write-string line stream))
            (destructuring-bind (base ours theirs) (rest chunk)
              (incf count)
              (marker #\< ours-label)
              (put ours)
              (when (eq style :diff3)
                (marker #\| base-label)
                (put base))
              (marker #\= nil)
              (put theirs)
              (marker #\> theirs-label)))))
    count))

;;; MERGE-SOURCE.

(defun line-merged-node (old ours theirs)
  "A node of kind :OPAQUE for the merge of the lines of the texts of the
nodes OLD, OURS and THEIRS, or NIL when the merge of lines has a conflict
too.  The node's label is the whole text, the trivia before it included."
  (let ((chunks (merge-lines (text-lines (write-source old))
                             (text-lines (write-source ours))
                             (text-lines (write-source theirs)))))
    (unless (find :changed chunks :key #'first)
      (make-node :opaque :label (with-output-to-string (out nil :element-type 'character)
                                  (dolist (chunk chunks)
                                    (dolist (line (second chunk)) (write-string line out))))))))

(defvar *merge-base* nil
  "While MERGE-SOURCE merges, the tree of the base, where a fallback finds
the node two replaces replace.")

(defun node-at (tree path)
  "The node at PATH in the tree TREE."
  (dolist (index path tree)
    (setf tree (aref (node-children tree) index))))

(defun line-fallback (conflict)
  "For a conflict of two replaces of one node, where the node or a new
one is opaque or a replace was made over the node budget: a list of one
edit that replaces the node with a merge of the lines of the three, or
NIL when that merge has a conflict too or doesn't apply."
  (let ((ours (conflict-ours conflict))
        (theirs (conflict-theirs conflict)))
    (when (and (= (length ours) 1) (= (length theirs) 1))
      (let ((a (first ours))
            (b (first theirs)))
        (when (and (eq (edit-kind a) :replace) (eq (edit-kind b) :replace)
                   (equal (edit-path a) (edit-path b)))
          (let* ((old (node-at *merge-base* (edit-path a)))
                 (reason (cond ((or (eq (node-kind old) :opaque)
                                    (eq (node-kind (edit-tree a)) :opaque)
                                    (eq (node-kind (edit-tree b)) :opaque))
                                :opaque)
                               ((or (eq (provenance-fallback (edit-provenance a)) :over-budget)
                                    (eq (provenance-fallback (edit-provenance b)) :over-budget))
                                :over-budget))))
            (when reason
              (let ((node (line-merged-node old (edit-tree a) (edit-tree b))))
                (when node
                  (signal 'diff-fallback :reason reason :from :common-lisp :to :lines)
                  (list (make-edit :replace (edit-path a) nil node nil
                                   (make-provenance :definition :common-lisp
                                                    :granularity :line
                                                    :fallback reason))))))))))))

(defun merge-source (base ours theirs &key (style :merge) (marker-size 7)
                                           (ours-label "ours") (base-label "base")
                                           (theirs-label "theirs"))
  "Merge the sources OURS and THEIRS, each made from the source BASE.  Each
is a string or a tree READ-SOURCE made.  Three values: the merged text,
the list of the conflicts no handler resolved, and how many places in the
text hold conflict markers.

Each side is diffed with BASE as DIFF-SOURCE diffs, and the scripts are
merged with MERGE-SCRIPTS, so that only what the sides changed changes:
the rest of BASE is kept character for character.  When both sides
replace one node and the node, or a new one, is opaque text, or a replace
was made over the node budget, the lines of the three are merged as
diff3 merges them, and when that merge is clean it is taken and
DIFF-FALLBACK is signalled.  A conflict that is not resolved is written
with git's markers, each on a line of its own, around the lines where
the two sides' edits make the text differ: <<<<<<< OURS-LABEL, our lines,
=======, their lines, and >>>>>>> THEIRS-LABEL, with ||||||| BASE-LABEL
and the base's lines before the ======= when STYLE is :DIFF3.  A label
that is empty leaves its marker bare.  MARKER-SIZE is the length of a
marker."
  (unless (member style '(:merge :diff3))
    (error 'structural-diff-type-error :datum style :expected-type '(member :merge :diff3)))
  (unless (typep marker-size '(integer 1))
    (error 'structural-diff-type-error :datum marker-size :expected-type '(integer 1)))
  (dolist (label (list ours-label base-label theirs-label))
    (unless (stringp label)
      (error 'structural-diff-type-error :datum label :expected-type 'string)))
  (let* ((tree (source-tree base))
         (*merge-base* tree))
    (multiple-value-bind (script conflicts with-ours with-theirs)
        (handler-bind ((merge-conflict
                         (lambda (condition)
                           (let* ((conflict (merge-conflict-conflict condition))
                                  (edits (line-fallback conflict)))
                             (when edits
                               (invoke-restart (find-restart 'use-edits condition) edits))))))
          (merge-edits tree (diff-source tree ours) (diff-source tree theirs)))
      (let ((merged (patch-source tree script)))
        (if (null conflicts)
            (values merged '() 0)
            (let* ((chunks (merge-lines (text-lines merged)
                                        (text-lines (patch-source tree with-ours))
                                        (text-lines (patch-source tree with-theirs))
                                        :resolve nil))
                   (chunks (loop for chunk in chunks
                                 collect (if (and (eq (first chunk) :changed)
                                                  (equal (third chunk) (fourth chunk)))
                                             (list :stable (third chunk))
                                             chunk)))
                   (count 0)
                   (text (with-output-to-string (out nil :element-type 'character)
                           (setf count (write-merged chunks out :style style
                                                                :marker-size marker-size
                                                                :ours-label ours-label
                                                                :base-label base-label
                                                                :theirs-label theirs-label)))))
              (values text conflicts count)))))))

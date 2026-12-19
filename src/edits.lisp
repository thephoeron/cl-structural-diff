;;;; src/edits.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Edit scripts, and the operations on them: DIFF, APPLY-EDITS, INVERT,
;;;; EDITS-OVERLAP-P, and printing a script as plain data and reading it
;;;; back.
;;;;
;;;; An edit script is a list of edits and a list of the regions that are
;;;; equal.  There are five kinds of edit:
;;;;
;;;;   :insert   a new subtree goes into a gap
;;;;   :delete   a subtree goes, except what a move takes out of it first
;;;;   :replace  a whole subtree is put in the place of another
;;;;   :move     a subtree goes from its place to a gap
;;;;   :trivia   a node takes new trivia, wherever it ends up
;;;;
;;;; DIFF makes :trivia edits only when asked to.  Without them a change of
;;;; trivia alone is no edit at level 1, and the equal region says so.
;;;;
;;;; Every edit is addressed against the base tree, never against what an
;;;; earlier edit made.  A path is a list of child indexes from the root.
;;;; A place, where an insert or a move lands, is a gap among the children
;;;; of a node of the base, written (:at path gap): gap 0 is before the
;;;; first child and gap N after the last of N.  Edits that land in one gap
;;;; land in the order of the script.  A move may also land inside the tree
;;;; an insert brings in, written (:in insert path gap) with the path taken
;;;; in that tree; when the insert is not among the edits applied, the move
;;;; lands where the insert would have.
;;;;
;;;; A wrap is an insert of a node with no children of its own and the
;;;; moves that put base nodes into it; an unwrap is the delete of a node
;;;; and the moves that put its children in its place.  Each of those
;;;; edits is marked with the shape :wrap or :unwrap.
;;;;
;;;; Every edit and every equal region has a provenance: the definition
;;;; the caller named, the granularity (:node), the semantic level and the
;;;; reason for a fallback, if there was one.

(in-package #:cl-structural-diff/edits)

;;; The data.

(defstruct (provenance (:constructor make-provenance
                           (&key definition (granularity :node) (level 1) fallback))
                       (:copier nil) (:predicate nil))
  "How an edit or an equal region was produced: the DEFINITION the caller
named, the GRANULARITY of the comparison (:node), the semantic LEVEL it was
made at, and FALLBACK, the reason a more primitive comparison was used, or
NIL."
  definition granularity level fallback)

(defstruct (edit (:constructor make-edit (kind path place tree shape provenance))
                 (:copier nil) (:predicate nil))
  "One edit.  KIND is :insert, :delete, :replace, :move or :trivia.  PATH is
the path of the node of the base it takes away, puts another in place of
or gives new trivia, or NIL for an insert.  PLACE is where an insert or a
move lands, or NIL.  TREE is the node an insert or a replace brings in,
the new trivia for a :trivia edit, or NIL.  SHAPE is :wrap,
:unwrap or NIL.  PROVENANCE says how it was produced."
  kind path place tree shape provenance)

(defstruct (equal-region (:conc-name region-)
                         (:constructor make-equal-region
                             (base-path target-path layout-changed-p provenance))
                         (:copier nil) (:predicate nil))
  "A subtree of the base that is equal to a subtree of the target: the
paths of the two, whether their trivia differ (a change of layout only,
set aside at level 1), and the provenance."
  base-path target-path layout-changed-p provenance)

(defstruct (edit-script (:conc-name script-)
                        (:constructor make-edit-script (edits regions))
                        (:copier nil) (:predicate nil))
  "An edit script: a list of EDITS, in order, and a list of REGIONS, the
equal regions."
  edits regions)

(setf (documentation 'provenance-definition 'function)
      "The definition the caller named, of a PROVENANCE."
      (documentation 'provenance-granularity 'function)
      "The granularity of the comparison, of a PROVENANCE: :NODE."
      (documentation 'provenance-level 'function)
      "The semantic level the comparison was made at, of a PROVENANCE."
      (documentation 'provenance-fallback 'function)
      "Why a more primitive comparison was used, of a PROVENANCE, or NIL."
      (documentation 'edit-kind 'function)
      "The kind of an EDIT: :INSERT, :DELETE, :REPLACE, :MOVE or :TRIVIA."
      (documentation 'edit-path 'function)
      "The path of the node of the base an EDIT takes away, puts another in
place of or gives new trivia, or NIL for an insert."
      (documentation 'edit-place 'function)
      "Where an insert or a move lands, or NIL, of an EDIT."
      (documentation 'edit-tree 'function)
      "The node an insert or a replace brings in, the new trivia of a :TRIVIA
edit, or NIL, of an EDIT."
      (documentation 'edit-shape 'function)
      "The shape of an EDIT: :WRAP, :UNWRAP or NIL."
      (documentation 'edit-provenance 'function)
      "The PROVENANCE of an EDIT, which says how it was produced."
      (documentation 'region-base-path 'function)
      "The path, in the base, of the subtree of an equal region."
      (documentation 'region-target-path 'function)
      "The path, in the target, of the subtree of an equal region."
      (documentation 'region-layout-changed-p 'function)
      "True when the trivia of the two subtrees of an equal region differ: a
change of layout only, set aside at level 1."
      (documentation 'region-provenance 'function)
      "The PROVENANCE of an equal region."
      (documentation 'script-edits 'function)
      "The edits of an EDIT-SCRIPT, in order."
      (documentation 'script-regions 'function)
      "The equal regions of an EDIT-SCRIPT.")

(defun bad-edit (edit reason)
  "Signal an EDIT-ERROR about EDIT for REASON."
  (error 'edit-error :edit edit :reason reason))

(defun check-node (object)
  "Signal a STRUCTURAL-DIFF-TYPE-ERROR unless OBJECT is a node."
  (unless (typep object 'node)
    (error 'structural-diff-type-error :datum object :expected-type 'node)))

(defun rebuild (node children)
  "NODE itself when CHILDREN, a list, are its own children; otherwise a new
node like NODE with CHILDREN."
  (if (and (= (length children) (length (node-children node)))
           (every #'eq children (node-children node)))
      node
      (make-node (node-kind node) :label (node-label node)
                                  :label-test (node-label-test node)
                                  :source-range (node-source-range node)
                                  :trivia (node-trivia node)
                                  :children children)))

(defun trivia-differ-p (a b)
  "True if the trivia of a node under A differs, by EQUAL, from the trivia
of the node at the same place under B.  A and B are equal trees."
  (or (not (equal (node-trivia a) (node-trivia b)))
      (some #'trivia-differ-p (node-children a) (node-children b))))

;;; From a matching to a script.

(defun stayers (base target)
  "Mark the children of the occurrence TARGET that keep their place: of
those whose partners are children of BASE, the longest run whose
partners' indexes rise, one such run, the same every time, when there
are several."
  (let* ((candidates (loop for y across (occ-children target)
                           when (and (occ-partner y) (eq (occ-parent (occ-partner y)) base))
                             collect y))
         (count (length candidates))
         (items (make-array count :initial-contents candidates))
         (ends (make-array (1+ count) :initial-element nil))
         (before (make-array count :initial-element nil))
         (longest 0))
    ;; Patience sorting: ENDS holds, for each length, the item that ends
    ;; the run of that length with the smallest last index so far.
    (dotimes (k count)
      (let* ((index (occ-index (occ-partner (aref items k))))
             (low 1)
             (high longest))
        (loop while (<= low high)
              do (let ((middle (floor (+ low high) 2)))
                   (if (< (occ-index (occ-partner (aref items (aref ends middle)))) index)
                       (setf low (1+ middle))
                       (setf high (1- middle)))))
        (setf (aref before k) (and (> low 1) (aref ends (1- low)))
              (aref ends low) k
              longest (max longest low))))
    (loop for k = (and (plusp longest) (aref ends longest)) then (aref before k)
          while k
          do (setf (occ-stays (aref items k)) t))))

(defun cut (occ)
  "The tree an insert brings in for the target occurrence OCC, which has
no partner: its node with every child that has a partner left out, and so
on down."
  (let ((node (occ-node occ)))
    (make-node (node-kind node) :label (node-label node)
                                :label-test (node-label-test node)
                                :source-range (node-source-range node)
                                :trivia (node-trivia node)
                                :children (loop for child across (occ-children occ)
                                                unless (occ-partner child)
                                                  collect (cut child)))))

(defun script-from-matching (base target provenance level &optional trivia)
  "The edit script from the base to the target, whose root occurrences
BASE and TARGET carry the partners of a matching.  When TRIVIA is true,
each pair of partners whose own trivia differ, by EQUAL, gets a :TRIVIA
edit that gives the base node the target's trivia."
  (let ((edits '())
        (forced (make-provenance :definition (provenance-definition provenance)
                                 :level (provenance-level provenance)
                                 :fallback :over-budget)))
    (labels ((emit (kind path place tree &optional (prov provenance))
               (let ((edit (make-edit kind path place tree nil prov)))
                 (push edit edits)
                 edit))
             (emit-range (b items slots gap)
               ;; ITEMS are the children of the partner of B between two
               ;; stayers, and SLOTS the children of B between them.
               (let ((free-slots (remove-if-not #'free-p slots))
                     (free-items (remove-if-not #'free-p items))
                     (replaced (make-hash-table :test 'eq)))
                 (loop for slot in free-slots
                       for item in free-items
                       do (setf (gethash item replaced) slot))
                 (dolist (item items)
                   (let ((slot (gethash item replaced)))
                     (cond (slot
                            (when (occ-forced slot)
                              (signal 'diff-fallback :reason :over-budget
                                                     :from :tree-edit-distance :to :replace))
                            (setf (occ-edit slot)
                                  (emit :replace (occ-path slot) nil (occ-node item)
                                        (if (occ-forced slot) forced provenance))
                                  (occ-edit item) (occ-edit slot)
                                  gap (1+ (occ-index slot))))
                           ((occ-partner item)
                            (setf (occ-edit (occ-partner item))
                                  (emit :move (occ-path (occ-partner item))
                                        (list :at (occ-path b) gap) nil)))
                           (t
                            (setf (occ-edit item)
                                  (emit :insert nil (list :at (occ-path b) gap) (cut item)))))))
                 (dolist (slot slots)
                   (unless (or (occ-partner slot) (occ-edit slot))
                     (setf (occ-edit slot) (emit :delete (occ-path slot) nil nil))))))
             (emit-pair (b y)
               (when (and trivia
                          (not (equal (node-trivia (occ-node b)) (node-trivia (occ-node y)))))
                 (emit :trivia (occ-path b) nil (node-trivia (occ-node y))))
               (stayers b y)
               (let ((xs (occ-children b))
                     (start 0)
                     (items '()))
                 (loop for child across (occ-children y)
                       do (if (occ-stays child)
                              (let ((index (occ-index (occ-partner child))))
                                (emit-range b (nreverse items)
                                            (loop for i from start below index
                                                  collect (aref xs i))
                                            start)
                                (setf items '()
                                      start (1+ index)))
                              (push child items)))
                 (emit-range b (nreverse items)
                             (loop for i from start below (length xs) collect (aref xs i))
                             start))
               (loop for child across (occ-children y)
                     do (cond ((occ-partner child)
                               (emit-pair (occ-partner child) child))
                              ((eq (edit-kind (occ-edit child)) :insert)
                               (emit-inside (occ-edit child) child '())))))
             (emit-inside (insert occ path)
               ;; OCC is a target occurrence inside the tree INSERT brings
               ;; in, at PATH in that tree.
               (let ((own 0))
                 (loop for child across (occ-children occ)
                       do (cond ((occ-partner child)
                                 (setf (occ-edit (occ-partner child))
                                       (emit :move (occ-path (occ-partner child))
                                             (list :in insert path own) nil))
                                 (emit-pair (occ-partner child) child))
                                (t
                                 (emit-inside insert child (append path (list own)))
                                 (incf own)))))))
      (cond ((eq (occ-partner base) target)
             (emit-pair base target)
             (let ((edits (nreverse edits)))
               (mark-shapes base edits)
               (make-edit-script edits (equal-regions target provenance level))))
            (t
             (make-edit-script (list (make-edit :replace '() nil (occ-node target) nil provenance))
                               '()))))))

(defun equal-regions (target provenance level)
  "The equal regions of a matching: each occurrence under the target
occurrence TARGET, the first met on its way down, that has a partner
equal to it at LEVEL."
  (let ((regions '()))
    (labels ((walk (occ)
               (let ((partner (occ-partner occ)))
                 (if (and partner (level-equal-p level (occ-node partner) (occ-node occ)))
                     (push (make-equal-region (occ-path partner) (occ-path occ)
                                              (trivia-differ-p (occ-node partner) (occ-node occ))
                                              provenance)
                           regions)
                     (loop for child across (occ-children occ)
                           do (walk child))))))
      (walk target))
    (nreverse regions)))

(defun mark-shapes (base edits)
  "Mark the wraps and the unwraps among EDITS, a script against the base
whose root occurrence is BASE.  A wrap is an insert of a node with no
children, and the moves into it of children of the node it lands under
that sit next to each other, with nothing that stays in its place between
them and the gap.  An unwrap is the delete of a node with children, all
of which move in order to one gap of its parent, landing there next to
each other, with nothing that stays between that gap and the node."
  (flet ((clear-between-p (parent from to)
           ;; True if no child of PARENT from index FROM below index TO is
           ;; still there after the edits.
           (loop for i from (min from to) below (max from to)
                 never (null (occ-edit (aref (occ-children parent) i))))))
    (dolist (edit edits)
      (case (edit-kind edit)
        (:insert
         (let* ((moves (remove-if-not (lambda (move)
                                        (and (eq (edit-kind move) :move)
                                             (eq (second (edit-place move)) edit)))
                                      edits))
                (parent (occ-at base (second (edit-place edit))))
                (gap (third (edit-place edit)))
                (sources (mapcar (lambda (move) (occ-at base (edit-path move))) moves))
                (first-index (and sources (occ-index (first sources)))))
           (when (and sources
                      (zerop (length (node-children (edit-tree edit))))
                      (loop for source in sources
                            for index from first-index
                            always (and (eq (occ-parent source) parent)
                                        (= (occ-index source) index)))
                      (clear-between-p parent gap first-index))
             (dolist (e (cons edit moves))
               (setf (edit-shape e) :wrap)))))
        (:delete
         (let* ((occ (occ-at base (edit-path edit)))
                (children (coerce (occ-children occ) 'list))
                (moves (mapcar #'occ-edit children))
                (place (and (typep (first moves) 'edit) (edit-place (first moves)))))
           (when (and children
                      (every (lambda (move)
                               (and (typep move 'edit)
                                    (eq (edit-kind move) :move)
                                    (equal (edit-place move) place)))
                             moves)
                      (eq (first place) :at)
                      (equal (second place) (occ-path (occ-parent occ)))
                      ;; The moves land in the order of the children, with
                      ;; nothing landing between them.
                      (search moves (remove-if-not (lambda (other)
                                                     (equal (edit-place other) place))
                                                   edits))
                      (clear-between-p (occ-parent occ) (third place) (occ-index occ)))
             (dolist (e (cons edit moves))
               (setf (edit-shape e) :unwrap)))))))))

;;; DIFF.

(defun diff (base target &key definition (min-size 2) (threshold 1/2) (budget 64) (level 1)
                             key trivia)
  "The edit script that makes the tree whose root is the node BASE into the
tree whose root is the node TARGET.  DEFINITION is recorded in the
provenance of every edit and region.  MIN-SIZE is the smallest subtree that
is matched wherever it sits, THRESHOLD the least SIMILARITY at which two
subtrees over the budget are paired, BUDGET the most nodes a gap may hold
for the exact tree edit distance, and LEVEL the semantic level (only 1,
layout, so far).  KEY, a function of a node or NIL, gives the children
of the two roots keys: children with the same key are paired first.  When
TRIVIA is true, the script also gives every node that stays the trivia of
the node it stands for, with :TRIVIA edits.  A replace made because a gap
was over the budget signals DIFF-FALLBACK with the reason :OVER-BUDGET,
and its provenance says so.  An error of type STRUCTURAL-DIFF-TYPE-ERROR
is signalled when BASE or TARGET is not a node, MIN-SIZE is not a positive
integer, THRESHOLD is not a real from 0 to 1, BUDGET is not a
non-negative integer, KEY is neither NIL nor a function designator, or
LEVEL is not a level."
  (check-node base)
  (check-node target)
  (loop for type in '((integer 1) (real 0 1) (integer 0) (or function symbol))
        for datum in (list min-size threshold budget key)
        do (unless (typep datum type)
             (error 'structural-diff-type-error :datum datum :expected-type type)))
  (level-equal-p level base base)
  (multiple-value-bind (b y) (match-trees base target :min-size min-size :threshold threshold
                                                      :budget budget :level level :key key)
    (script-from-matching b y (make-provenance :definition definition :level level) level
                          trivia)))

;;; APPLY-EDITS.

(defun edit-list (script)
  "The edits of SCRIPT, an edit script or a list of edits, after checking
that they are edits."
  (let ((edits (if (typep script 'edit-script) (script-edits script) script)))
    (unless (and (listp edits) (every (lambda (edit) (typep edit 'edit)) edits))
      (error 'structural-diff-type-error :datum script
                                         :expected-type '(or edit-script list)))
    edits))

(defun under-p (prefix path)
  "True if the path PREFIX is PATH or a path above it."
  (and (<= (length prefix) (length path))
       (every #'= prefix path)))

(defun proper-length (object)
  "The length of OBJECT if it is a proper list, and NIL otherwise."
  (and (listp object) (ignore-errors (list-length object))))

(defun resolve-place (edit place root present)
  "Where PLACE, the place of EDIT, lands among the edits PRESENT (a table
of the edits applied): two values, the key of the gap in the tables of
APPLY-EDITS, and the occurrence of the base it lands under."
  (let ((length (proper-length place)))
    (cond ((and (eql length 3) (eq (first place) :at) (listp (second place)))
           (destructuring-bind (path gap) (rest place)
             (let ((occ (occ-at root path)))
               (unless occ
                 (bad-edit edit :no-such-node))
               (unless (and (typep gap '(integer 0)) (<= gap (length (occ-children occ))))
                 (bad-edit edit :out-of-range))
               (values (list :at occ gap) occ))))
          ((and (eql length 4) (eq (first place) :in) (listp (third place))
                (typep (second place) 'edit)
                (eq (edit-kind (second place)) :insert)
                (eq (first (edit-place (second place))) :at))
           (destructuring-bind (insert path gap) (rest place)
             (multiple-value-bind (key occ) (resolve-place insert (edit-place insert) root present)
               (if (gethash insert present)
                   (let ((node (edit-tree insert)))
                     (dolist (index path)
                       (unless (and (typep index '(integer 0))
                                    (< index (length (node-children node))))
                         (bad-edit edit :no-such-node))
                       (setf node (aref (node-children node) index)))
                     (unless (and (typep gap '(integer 0)) (<= gap (length (node-children node))))
                       (bad-edit edit :out-of-range))
                     (values (list :in insert path gap) occ))
                   (values key occ)))))
          (t
           (bad-edit edit :malformed)))))

(defun prepare (base edits)
  "Check EDITS against the tree BASE.  Four values: the occurrence of the
root of BASE, a table of the occurrences the edits take away, with the
edit that does so, a table of the edits that land in each gap, in order,
and a table of the occurrences that a :TRIVIA edit gives new trivia, with
that edit."
  (let ((root (occurrences base))
        (removed (make-hash-table :test 'eq))
        (retrivia (make-hash-table :test 'eq))
        (landings (make-hash-table :test 'equal))
        (present (make-hash-table :test 'eq))
        (under (make-hash-table :test 'eq)))
    (dolist (edit edits)
      (when (gethash edit present)
        (bad-edit edit :twice))
      (setf (gethash edit present) t))
    (dolist (edit edits)
      (let ((kind (edit-kind edit)))
        (unless (and (member kind '(:insert :delete :replace :move :trivia))
                     (or (member kind '(:delete :move :trivia)) (typep (edit-tree edit) 'node)))
          (bad-edit edit :malformed))
        (when (eq kind :trivia)
          (let ((occ (and (listp (edit-path edit)) (occ-at root (edit-path edit)))))
            (unless occ
              (bad-edit edit :no-such-node))
            (when (gethash occ retrivia)
              (bad-edit edit :twice))
            (setf (gethash occ retrivia) edit)))
        (unless (member kind '(:insert :trivia))
          (let ((occ (and (listp (edit-path edit)) (occ-at root (edit-path edit)))))
            (unless occ
              (bad-edit edit :no-such-node))
            (when (and (eq occ root) (not (eq kind :replace)))
              (bad-edit edit :root))
            (when (gethash occ removed)
              (bad-edit edit :twice))
            (setf (gethash occ removed) edit)))
        (when (member kind '(:insert :move))
          (multiple-value-bind (key occ) (resolve-place edit (edit-place edit) root present)
            (when (and (eq kind :insert) (eq (first key) :in))
              (bad-edit edit :malformed))
            (setf (gethash edit under) occ)
            (push edit (gethash key landings))))))
    (maphash (lambda (key list)
               (setf (gethash key landings) (nreverse list)))
             landings)
    ;; Nothing may act on, or land at, a node under one that is deleted
    ;; or replaced, except a move out of a deleted node; and a move may
    ;; not land under the node it moves.  A node that moves takes what is
    ;; under it along, out of what is deleted around it, so the look up
    ;; from a node stops at a node that moves: that node is checked for
    ;; itself.  A :TRIVIA edit may not act on a node that is deleted or
    ;; replaced either, so its look up starts at the node itself.
    (dolist (edit edits)
      (let ((source (and (not (eq (edit-kind edit) :insert)) (occ-at root (edit-path edit)))))
        (loop for occ = (and source (if (eq (edit-kind edit) :trivia)
                                        source
                                        (occ-parent source)))
                then (occ-parent occ)
              for other = (and occ (gethash occ removed))
              while (and occ (not (and other (eq (edit-kind other) :move))))
              do (when (and other
                            (or (eq (edit-kind other) :replace)
                                (not (eq (edit-kind edit) :move))))
                   (bad-edit edit :inside-removed)))
        (loop for occ = (gethash edit under) then (occ-parent occ)
              for other = (and occ (gethash occ removed))
              while occ
              do (when (eq occ source)
                   (bad-edit edit :cycle))
                 (when other
                   (if (eq (edit-kind other) :move)
                       (return)
                       (bad-edit edit :inside-removed))))))
    (values root removed landings retrivia)))

(defun build (base edits)
  "Apply EDITS to the tree BASE.  Two values: the new tree, and a tree of
origins that has the shape of the new tree, each of whose nodes is a cons
of the occurrence of the base the node was made from, or NIL, and the list
of the origins of its children."
  (multiple-value-bind (root removed landings retrivia) (prepare base edits)
    (let ((replacement (gethash root removed)))
      (if replacement
          (values (edit-tree replacement) (list nil))
          (let ((built 0))
            (labels ((landed (key)
                       (loop for edit in (gethash key landings)
                             collect (progn
                                       (incf built)
                                       (if (eq (edit-kind edit) :insert)
                                           (from-tree edit (edit-tree edit) '())
                                           (from-base (occ-at root (edit-path edit)))))))
                     (from-base (occ)
                       (let ((pieces '())
                             (children (occ-children occ)))
                         (dotimes (gap (1+ (length children)))
                           (dolist (piece (landed (list :at occ gap)))
                             (push piece pieces))
                           (when (< gap (length children))
                             (let* ((child (aref children gap))
                                    (edit (gethash child removed)))
                               (cond ((null edit)
                                      (push (from-base child) pieces))
                                     ((eq (edit-kind edit) :replace)
                                      (push (cons (edit-tree edit) (list nil)) pieces))))))
                         (setf pieces (nreverse pieces))
                         (let ((node (rebuild (occ-node occ) (mapcar #'car pieces)))
                               (edit (gethash occ retrivia)))
                           (cons (if edit
                                     (make-node (node-kind node)
                                                :label (node-label node)
                                                :label-test (node-label-test node)
                                                :source-range (node-source-range node)
                                                :trivia (edit-tree edit)
                                                :children (node-children node))
                                     node)
                                 (cons occ (mapcar #'cdr pieces))))))
                     (from-tree (insert node path)
                       (let ((pieces '())
                             (children (node-children node)))
                         (dotimes (gap (1+ (length children)))
                           (dolist (piece (landed (list :in insert path gap)))
                             (push piece pieces))
                           (when (< gap (length children))
                             (push (from-tree insert (aref children gap)
                                              (append path (list gap)))
                                   pieces)))
                         (setf pieces (nreverse pieces))
                         (cons (rebuild node (mapcar #'car pieces))
                               (cons nil (mapcar #'cdr pieces))))))
              (let ((result (from-base root))
                    (landing-count (loop for edit in edits
                                         count (member (edit-kind edit) '(:insert :move)))))
                (unless (= built landing-count)
                  (bad-edit (find-if (lambda (edit) (eq (edit-kind edit) :move)) edits)
                              :cycle))
                (values (car result) (cdr result)))))))))

(defun apply-edits (base script)
  "The tree that SCRIPT, an edit script or a list of edits, makes of the
tree whose root is the node BASE.  BASE is not changed, and the new tree
shares with it the subtrees that are not changed.  An error of type
EDIT-ERROR is signalled when the edits don't fit BASE: a path that leads
nowhere, a gap out of range, two edits on one node, an edit on the root
other than a replace, an edit on or into what another deletes or
replaces, or a move into itself."
  (check-node base)
  (values (build base (edit-list script))))

;;; INVERT.

(defun invert (script base)
  "The edit script that undoes SCRIPT, an edit script or a list of edits,
which applies to the tree whose root is the node BASE.  The new script
applies to the tree SCRIPT makes of BASE, and makes BASE of it.  It keeps
the definition and the level of the first edit or region of SCRIPT."
  (check-node base)
  (let ((edits (edit-list script)))
    (multiple-value-bind (result origins) (build base edits)
      (let* ((first (or (first edits)
                        (and (typep script 'edit-script) (first (script-regions script)))))
             (provenance (if first
                             (let ((old (if (typep first 'edit)
                                            (edit-provenance first)
                                            (region-provenance first))))
                               (make-provenance :definition (provenance-definition old)
                                                :level (provenance-level old)))
                             (make-provenance)))
             (level (provenance-level provenance))
             (new-base (occurrences result))
             (new-target (occurrences base)))
        (labels ((walk (occ origin)
                   (when (car origin)
                     (pair occ (occ-at new-target (occ-path (car origin)))))
                   (loop for child across (occ-children occ)
                         for child-origin in (cdr origin)
                         do (walk child child-origin))))
          (walk new-base origins))
        (script-from-matching new-base new-target provenance level t)))))

;;; Overlap.

(defun edit-source (edit)
  "The path of the node EDIT takes away, or NIL for an insert."
  (and (not (eq (edit-kind edit) :insert)) (edit-path edit)))

(defun edit-landing (edit)
  "The path of the node of the base under which EDIT lands, or NIL when it
does not land."
  (let ((place (edit-place edit)))
    (and (member (edit-kind edit) '(:insert :move))
         (if (eq (first place) :at)
             (second place)
             (edit-landing (second place))))))

(defun touches-p (a b)
  "True if the edit A acts on or lands at what the edit B acts on, deletes
or replaces, or lands inside the tree B inserts.  A :TRIVIA edit and a
move of the same node don't touch: the node takes its new trivia
wherever it lands."
  (let ((removed (and (member (edit-kind b) '(:delete :replace)) (edit-path b)))
        (source (edit-source a))
        (landing (edit-landing a)))
    (or (and source (edit-source b) (equal source (edit-source b))
             (not (and (member (edit-kind a) '(:trivia :move))
                       (member (edit-kind b) '(:trivia :move))
                       (not (eq (edit-kind a) (edit-kind b))))))
        (and removed landing (under-p removed landing))
        (and removed source (under-p removed source)
             (not (and (eq (edit-kind b) :delete) (eq (edit-kind a) :move))))
        (and (eq (edit-kind a) :move)
             (eq (first (edit-place a)) :in)
             (eq (second (edit-place a)) b)))))

(defun edits-overlap-p (a b)
  "True if the edits A and B, of scripts against the same base, overlap:
both act on one node, one lands at or under a node the other deletes or
replaces, one acts on a node under one the other deletes or replaces
(except a move out of a deleted node), or one is a move that lands inside
the tree the other inserts."
  (unless (and (typep a 'edit) (typep b 'edit))
    (error 'structural-diff-type-error :datum (if (typep a 'edit) b a) :expected-type 'edit))
  (or (touches-p a b) (touches-p b a)))

;;; Printing and reading.

(defun printable-p (object)
  "True if OBJECT prints readably and reads back the same under standard
I/O syntax: a string, a character, a number, an interned symbol whose
package exists, or a list of such things."
  (typecase object
    (null t)
    (cons (and (printable-p (car object))
               (loop for tail = (cdr object) then (cdr tail)
                     while (consp tail)
                     always (printable-p (car tail))
                     finally (return (printable-p tail)))))
    (symbol (and (symbol-package object) t))
    ((or string character number) t)
    (t nil)))

(defun printable (object)
  "OBJECT, after checking that it is PRINTABLE-P."
  (unless (printable-p object)
    (error 'structural-diff-type-error
           :datum object
           :expected-type '(or string character number (and symbol (satisfies symbol-package)) list)))
  object)

(defun node-to-sexp (node)
  "NODE as plain data: (:node kind label (child ...)), with :source-range
and :trivia after it when they are not NIL."
  (when (node-label-test node)
    (error 'structural-diff-type-error :datum (node-label-test node) :expected-type 'null))
  (append (list :node (printable (node-kind node)) (printable (node-label node))
                (map 'list #'node-to-sexp (node-children node)))
          (and (node-source-range node)
               (list :source-range (printable (node-source-range node))))
          (and (node-trivia node)
               (list :trivia (printable (node-trivia node))))))

(defun provenance-to-sexp (provenance)
  "PROVENANCE as plain data."
  (list :provenance
        (printable (provenance-definition provenance))
        (printable (provenance-granularity provenance))
        (printable (provenance-level provenance))
        (printable (provenance-fallback provenance))))

(defun script-to-sexp (script)
  "SCRIPT, an edit script, as plain data that prints readably under
standard I/O syntax and that SEXP-TO-SCRIPT reads back:

  (:edit-script (edit ...) (region ...))

where an edit is (kind path place tree shape provenance), with the
trivia itself in place of the tree for a :trivia edit, a tree is
(:node kind label (child ...)) with :source-range and :trivia after it when
they are not NIL, a place is (:at path gap) or (:in k path gap) with K the
position in the list of the insert it lands in, a region is (:region
base-path target-path layout-changed-p provenance), and a provenance is
(:provenance definition granularity level fallback).

Labels, definitions, source ranges and trivia must be strings,
characters, numbers, interned symbols, or lists of them; anything else,
and a node with a label test, signals an error of type
STRUCTURAL-DIFF-TYPE-ERROR."
  (unless (typep script 'edit-script)
    (error 'structural-diff-type-error :datum script :expected-type 'edit-script))
  (let ((edits (script-edits script)))
    (list :edit-script
          (mapcar (lambda (edit)
                    (let ((place (edit-place edit)))
                      (list (edit-kind edit)
                            (edit-path edit)
                            (cond ((null place) nil)
                                  ((eq (first place) :at) place)
                                  (t (let ((position (position (second place) edits)))
                                       (unless position
                                         (bad-edit edit :malformed))
                                       (list* :in position (cddr place)))))
                            (if (eq (edit-kind edit) :trivia)
                                (printable (edit-tree edit))
                                (and (edit-tree edit) (node-to-sexp (edit-tree edit))))
                            (edit-shape edit)
                            (provenance-to-sexp (edit-provenance edit)))))
                  edits)
          (mapcar (lambda (region)
                    (list :region
                          (region-base-path region)
                          (region-target-path region)
                          (region-layout-changed-p region)
                          (provenance-to-sexp (region-provenance region))))
                  (script-regions script)))))

(defun path-p (object)
  "True if OBJECT is a proper list of non-negative integers."
  (and (proper-length object)
       (every (lambda (index) (typep index '(integer 0))) object)))

(defun sexp-to-node (form)
  "The node FORM, from NODE-TO-SEXP, stands for."
  (let ((parts (and (eq (first (and (proper-length form) form)) :node) (rest form))))
    (unless (and parts (proper-length (third parts)))
      (bad-edit form :malformed))
    (let ((children (mapcar #'sexp-to-node (third parts))))
      (handler-case
          (destructuring-bind (kind label ignored &key source-range trivia) parts
            (declare (ignore ignored))
            (make-node kind :label label :source-range source-range :trivia trivia
                            :children children))
        (error ()
          (bad-edit form :malformed))))))

(defun sexp-to-provenance (form)
  "The provenance FORM, from PROVENANCE-TO-SEXP, stands for."
  (unless (and (eql (proper-length form) 5) (eq (first form) :provenance))
    (bad-edit form :malformed))
  (destructuring-bind (definition granularity level fallback) (rest form)
    (make-provenance :definition definition :granularity granularity
                     :level level :fallback fallback)))

(defun sexp-to-edit (form)
  "The edit FORM, from SCRIPT-TO-SEXP, stands for, with its place as FORM
gives it."
  (unless (and (eql (proper-length form) 6)
               (path-p (second form))
               (or (null (second form)) (not (eq (first form) :insert)))
               (member (fifth form) '(nil :wrap :unwrap))
               (if (eq (first form) :trivia)
                   (and (null (third form)) (null (fifth form)))
                   (equal (rest (assoc (first form) '((:insert t t) (:delete nil nil)
                                                      (:replace nil t) (:move t nil))))
                          (list (and (third form) t) (and (fourth form) t)))))
    (bad-edit form :malformed))
  (make-edit (first form) (second form) (third form)
             (if (eq (first form) :trivia)
                 (fourth form)
                 (and (fourth form) (sexp-to-node (fourth form))))
             (fifth form)
             (sexp-to-provenance (sixth form))))

(defun sexp-to-script (form)
  "The edit script that FORM, as SCRIPT-TO-SEXP gives it, stands for.  A
form of another shape signals an error of type EDIT-ERROR with the reason
:MALFORMED and the part of FORM that is wrong."
  (unless (and (eql (proper-length form) 3) (eq (first form) :edit-script)
               (proper-length (second form)) (proper-length (third form)))
    (bad-edit form :malformed))
  (let ((edits (mapcar #'sexp-to-edit (second form))))
    (dolist (edit edits)
      (let ((place (edit-place edit)))
        (cond ((and (eql (proper-length place) 3) (eq (first place) :at)
                    (path-p (second place)) (typep (third place) '(integer 0))))
              ((and (eql (proper-length place) 4) (eq (first place) :in)
                    (typep (second place) `(integer 0 (,(length edits))))
                    (path-p (third place)) (typep (fourth place) '(integer 0)))
               (setf (edit-place edit)
                     (list* :in (nth (second place) edits) (cddr place))))
              (place
               (bad-edit place :malformed)))))
    (make-edit-script
     edits
     (mapcar (lambda (region-form)
               (unless (and (eql (proper-length region-form) 5) (eq (first region-form) :region)
                            (path-p (second region-form)) (path-p (third region-form)))
                 (bad-edit region-form :malformed))
               (make-equal-region (second region-form) (third region-form)
                                  (and (fourth region-form) t)
                                  (sexp-to-provenance (fifth region-form))))
             (third form)))))

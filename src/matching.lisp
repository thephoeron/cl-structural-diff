;;;; src/matching.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Matching: which node of one tree, the base, stands for which node of
;;;; another, the target.  The edit scripts of src/edits.lisp are worked
;;;; out from the pairs this file finds.
;;;;
;;;; The matcher works on occurrences, not on nodes.  An occurrence is one
;;;; place of a node in a tree: its node, its parent, its index among its
;;;; parent's children and its path from the root.  A node object may sit
;;;; at two places of one tree, and the two places are two occurrences.
;;;;
;;;; Two occurrences can be paired only when their nodes have the same kind
;;;; and the same label.  The matcher pairs them in four steps.
;;;;
;;;;   1. The roots are paired.  When they can't be, nothing is paired, and
;;;;      the edit script replaces the whole tree.  When the caller gives a
;;;;      KEY, a function of a node, the children of the two roots that it
;;;;      gives the same key are paired next, and each such pair is
;;;;      matched inside, by steps 3 and 4, once step 2 is done.  A front
;;;;      end supplies the key: the core doesn't know what one means.
;;;;   2. Identical subtrees.  Every subtree of the target of at least
;;;;      MIN-SIZE nodes, the largest first, is paired with an equal subtree
;;;;      of the base wherever it sits, and so is everything under the two.
;;;;      When several subtrees of the base would do, the child of the
;;;;      partner of the target's parent at the same index is taken, then
;;;;      any child of that partner, then the one at the same path, then
;;;;      the first in the order a reader meets them.  Hash values are
;;;;      never used to choose, so the result is the same everywhere.
;;;;   3. For each pair, from the roots down, the children are aligned as
;;;;      two sequences: the longest common subsequence of children that
;;;;      are already partners or are equal.  Equal children left over are
;;;;      then paired too, wherever they sit among the children (they will
;;;;      be moves).
;;;;   4. Between two aligned children is a gap: the children of each side
;;;;      left over there.  A wrap or an unwrap is looked for first: a new
;;;;      node on one side whose children are a run of equal nodes on the
;;;;      other.  Then, when the gap holds at most BUDGET nodes, the exact
;;;;      tree edit distance of Zhang and Shasha pairs what is left.  Over
;;;;      the budget, the nodes are paired by SIMILARITY, the most similar
;;;;      first, and each pair goes through steps 3 and 4 in turn; what is
;;;;      left over in such a gap is marked, and the edit script replaces it
;;;;      as a fallback.
;;;;
;;;; SIMILARITY, EQUIVALENT-P and the hook for semantic levels,
;;;; LEVEL-EQUAL-P, are here too.

(in-package #:cl-structural-diff/matching)

;;; Levels.

(defgeneric level-equal-p (level a b)
  (:documentation "True if the trees whose roots are the nodes A and B are the same at the
semantic level LEVEL.  This is the hook for semantic levels: a level is a
method on it.  Level 1, layout, is the one this version has: it compares
trees by NODE-EQUAL, so source ranges and trivia do not count.  Any other
level signals an error of type STRUCTURAL-DIFF-TYPE-ERROR until a method
is defined for it.")
  (:method ((level (eql 1)) a b)
    (node-equal a b))
  (:method (level a b)
    (declare (ignore a b))
    (error 'structural-diff-type-error :datum level :expected-type '(eql 1))))

(defun equivalent-p (a b &key (level 1))
  "True if the trees whose roots are the nodes A and B are the same at the
semantic level LEVEL, 1 by default: see LEVEL-EQUAL-P."
  (level-equal-p level a b))

;;; Similarity.

(defun subtree-hashes (node)
  "The hash of every subtree of NODE, NODE's own included, as a list."
  (let ((hashes '()))
    (labels ((walk (node)
               (push (node-hash node) hashes)
               (loop for child across (node-children node)
                     do (walk child))))
      (walk node))
    hashes))

(defun similarity (a b)
  "How alike the trees whose roots are the nodes A and B are, as a rational
from 0 to 1: the Dice coefficient of the bags of the hashes of their
subtrees.  It is twice the number of subtrees the two have in common,
counted with repeats, over the number of subtrees of both.  Equal trees
give 1.  Subtrees are compared by hash only, so on the rare collision of
two hashes the answer is a little too high."
  (let ((counts (make-hash-table))
        (common 0)
        (total 0))
    (dolist (hash (subtree-hashes a))
      (incf (gethash hash counts 0))
      (incf total))
    (dolist (hash (subtree-hashes b))
      (incf total)
      (when (plusp (gethash hash counts 0))
        (decf (gethash hash counts))
        (incf common)))
    (/ (* 2 common) total)))

;;; Occurrences.

(defstruct (occurrence (:conc-name occ-) (:copier nil) (:predicate nil))
  "One place of a node in a tree.  NODE is the node, PARENT the occurrence
of its parent or NIL for the root, INDEX its index among its parent's
children, PATH the list of indexes from the root and CHILDREN a simple
vector of the occurrences of its children.  PARTNER is the occurrence in
the other tree it is paired with, or NIL.  The other slots are notes the
matcher and the edit script leave on it: FORCED when it was left over in a
gap over the budget, STAYS when it keeps its place among its parent's
children, and EDIT the edit that takes it away or brings it in."
  node parent (index 0) path children partner
  forced stays edit)

(defun occurrences (node)
  "The occurrence of the root of the tree NODE, with the occurrences of
everything under it."
  (labels ((walk (node parent index path)
             (let ((occ (make-occurrence :node node :parent parent :index index
                                         :path path)))
               (setf (occ-children occ)
                     (let* ((children (node-children node))
                            (occs (make-array (length children))))
                       (dotimes (i (length children) occs)
                         (setf (aref occs i)
                               (walk (aref children i) occ i (append path (list i)))))))
               occ)))
    (walk node nil 0 '())))

(defun occ-at (root path)
  "The occurrence at PATH, a list of indexes, under the occurrence ROOT, or
NIL when there is none."
  (dolist (index path root)
    (unless (and (typep index '(integer 0))
                 (< index (length (occ-children root))))
      (return nil))
    (setf root (aref (occ-children root) index))))

(defun map-occurrences (function root)
  "Call FUNCTION on ROOT and every occurrence under it, in the order a
reader meets them."
  (funcall function root)
  (loop for child across (occ-children root)
        do (map-occurrences function child)))

(defun occ-size (occ)
  "The number of nodes under OCC, its own included."
  (node-size (occ-node occ)))

(defun pairable-p (a b)
  "True if the occurrences A and B may be paired: their nodes have the
same kind and the same label."
  (let ((x (occ-node a))
        (y (occ-node b)))
    (and (eq (node-kind x) (node-kind y))
         (funcall (or (node-label-test x) (node-label-test y) #'label-equal)
                  (node-label x) (node-label y)))))

(defun pair (a b)
  "Make the occurrences A and B partners."
  (setf (occ-partner a) b
        (occ-partner b) a))

(defun pair-subtrees (a b)
  "Pair the occurrences A and B, whose subtrees are equal, and everything
under them, child by child."
  (pair a b)
  (loop for x across (occ-children a)
        for y across (occ-children b)
        do (pair-subtrees x y)))

(defun free-p (occ)
  "True if neither OCC nor any occurrence under it has a partner."
  (and (null (occ-partner occ))
       (every #'free-p (occ-children occ))))

;;; Keys.

(defun match-keys (base target key)
  "Pair the children of the root occurrences BASE and TARGET that KEY, a
function of a node, gives the same key, compared by EQUAL.  A child whose
key is NIL is left alone.  When a key comes more than once on a side, the
first of the base is paired with the first of the target, the second with
the second, and so on.  Two children are paired only when they may be.
The list of the pairs, as (base . target), in the order of the base."
  (let ((by-key (make-hash-table :test 'equal))
        (pairs '()))
    (loop for y across (occ-children target)
          for k = (funcall key (occ-node y))
          do (when k
               (push y (gethash k by-key))))
    (maphash (lambda (k list)
               (setf (gethash k by-key) (nreverse list)))
             by-key)
    (loop for x across (occ-children base)
          for k = (funcall key (occ-node x))
          do (when k
               (let ((y (pop (gethash k by-key))))
                 (when (and y (pairable-p x y))
                   (pair x y)
                   (push (cons x y) pairs)))))
    (nreverse pairs)))

;;; Step 1: identical subtrees.

(defun match-identical (base target min-size level)
  "Pair the subtrees of TARGET of at least MIN-SIZE nodes with equal
subtrees of BASE, the largest first."
  (let ((by-hash (make-hash-table))
        (targets '()))
    (map-occurrences (lambda (occ)
                       (when (>= (occ-size occ) min-size)
                         (push occ (gethash (node-hash (occ-node occ)) by-hash))))
                     base)
    (map-occurrences (lambda (occ)
                       (when (>= (occ-size occ) min-size)
                         (push occ targets)))
                     target)
    (setf targets (stable-sort (nreverse targets) #'> :key #'occ-size))
    (dolist (occ targets)
      (unless (occ-partner occ)
        (let* ((node (occ-node occ))
               (candidates (remove-if (lambda (candidate)
                                        (or (occ-partner candidate)
                                            (not (level-equal-p level (occ-node candidate) node))))
                                      (reverse (gethash (node-hash node) by-hash))))
               (parent (occ-parent occ))
               (home (and parent (occ-partner parent)))
               (best (or (and home
                              (find-if (lambda (candidate)
                                         (and (eq (occ-parent candidate) home)
                                              (= (occ-index candidate) (occ-index occ))))
                                       candidates))
                         (and home (find home candidates :key #'occ-parent))
                         (find (occ-path occ) candidates :key #'occ-path :test #'equal)
                         (first candidates))))
          (when best
            (pair-subtrees best occ)))))))

;;; Step 3: aligning children.

(defun align (base target level)
  "The longest common subsequence of the children of the occurrences BASE
and TARGET, as a list of (base-index . target-index) in order.  Two
children may be aligned when they are already partners, or when neither
has a partner and they are equal.  Children equal at the start and at the
end are taken off before the table is made, so the table is the size of
the part that differs."
  (let* ((xs (occ-children base))
         (ys (occ-children target))
         (n (length xs))
         (m (length ys)))
    (flet ((alignable-p (i j)
             (let ((x (aref xs i))
                   (y (aref ys j)))
               (if (occ-partner x)
                   (eq (occ-partner x) y)
                   (and (null (occ-partner y))
                        (level-equal-p level (occ-node x) (occ-node y)))))))
      (let* ((start (loop for k from 0 below (min n m)
                          while (alignable-p k k)
                          finally (return k)))
             (end (loop for k from 0 below (- (min n m) start)
                        while (alignable-p (- n k 1) (- m k 1))
                        finally (return k)))
             (rows (- n start end))
             (columns (- m start end))
             (table (make-array (list (1+ rows) (1+ columns)) :initial-element 0))
             (middle '()))
        ;; TABLE holds, at (I, J), the length of the longest common
        ;; subsequence of the middle children from I and from J on.
        (loop for i from (1- rows) downto 0
              do (loop for j from (1- columns) downto 0
                       do (setf (aref table i j)
                                (if (alignable-p (+ start i) (+ start j))
                                    (1+ (aref table (1+ i) (1+ j)))
                                    (max (aref table (1+ i) j) (aref table i (1+ j)))))))
        (let ((i 0) (j 0))
          (loop while (and (< i rows) (< j columns))
                do (cond ((alignable-p (+ start i) (+ start j))
                          (push (cons (+ start i) (+ start j)) middle)
                          (incf i)
                          (incf j))
                         ((>= (aref table (1+ i) j) (aref table i (1+ j)))
                          (incf i))
                         (t
                          (incf j)))))
        (append (loop for k from 0 below start collect (cons k k))
                (nreverse middle)
                (loop for k from end above 0
                      collect (cons (- n k) (- m k))))))))

;;; Step 4: the gaps.

(defun match-runs (wrappers others level)
  "Pair the children of each of WRAPPERS, occurrences without a partner,
with a run of OTHERS, a list of occurrences in order, that are equal to
them one by one and have no partner.  This finds wraps and unwraps."
  (dolist (wrapper wrappers)
    (let ((children (coerce (occ-children wrapper) 'list)))
      (when (and children
                 (null (occ-partner wrapper))
                 (every (lambda (child) (null (occ-partner child))) children))
        (loop for tail on others
              when (and (>= (length tail) (length children))
                        (every (lambda (other child)
                                 (and (null (occ-partner other))
                                      (level-equal-p level (occ-node other) (occ-node child))))
                               tail children))
                do (mapc #'pair-subtrees tail children)
                   (return))))))

(defun forest-arrays (roots)
  "The nodes of the forest whose trees are the occurrences ROOTS, for
Zhang and Shasha's algorithm.  Two values: a vector of the occurrences in
postorder, from index 1, with NIL at index 0 and NIL for a root above them
all at the last index; and a vector of the index of the leftmost leaf
under each."
  (let ((nodes (make-array 1 :adjustable t :fill-pointer 1 :initial-element nil))
        (leftmost (make-array 1 :adjustable t :fill-pointer 1 :initial-element 0)))
    (labels ((add (occ first)
               (vector-push-extend occ nodes)
               (let ((index (1- (fill-pointer nodes))))
                 (vector-push-extend (or first index) leftmost)
                 (or first index)))
             (walk (occ)
               (let ((first nil))
                 (loop for child across (occ-children occ)
                       do (let ((leaf (walk child)))
                            (unless first
                              (setf first leaf))))
                 (add occ first))))
      (let ((first nil))
        (dolist (root roots)
          (let ((leaf (walk root)))
            (unless first
              (setf first leaf))))
        (add nil first)))
    (values nodes leftmost)))

(defun keyroots (leftmost)
  "The key roots of a forest whose leftmost leaves are LEFTMOST: for each
leftmost leaf, the highest node that has it, in increasing order."
  (let ((highest (make-hash-table)))
    (loop for i from 1 below (length leftmost)
          do (setf (gethash (aref leftmost i) highest) i))
    (loop for i from 1 below (length leftmost)
          when (= i (gethash (aref leftmost i) highest))
            collect i)))

(defun zhang-shasha (base-roots target-roots delete insert rename)
  "The tree edit distance of Zhang and Shasha (SIAM Journal on Computing,
1989) between the forests whose trees are the occurrences BASE-ROOTS and
TARGET-ROOTS.  DELETE and INSERT are functions of an occurrence, and
RENAME of two, that give the cost of each step: a non-negative integer,
or NIL where the step is not allowed.  Two values: the distance, and the
pairs of the mapping, as a list of (base . target) occurrences.  Where
several mappings cost the same, the one taken is the one the backtrack
meets first, preferring a deletion, then an insertion, then a pair."
  (multiple-value-bind (xs lx) (forest-arrays base-roots)
    (multiple-value-bind (ys ly) (forest-arrays target-roots)
      (let* ((n (1- (length xs)))
             (m (1- (length ys)))
             (infinity (1+ (+ (loop for i from 1 below n sum (funcall delete (aref xs i)))
                              (loop for j from 1 below m sum (funcall insert (aref ys j))))))
             (trees (make-array (list (1+ n) (1+ m)) :initial-element 0))
             (pairs '()))
        (labels ((delete-cost (i)
                   (if (aref xs i) (funcall delete (aref xs i)) 0))
                 (insert-cost (j)
                   (if (aref ys j) (funcall insert (aref ys j)) 0))
                 (rename-cost (i j)
                   (let ((x (aref xs i))
                         (y (aref ys j)))
                     (cond ((and (null x) (null y)) 0)
                           ((or (null x) (null y)) infinity)
                           (t (or (funcall rename x y) infinity)))))
                 (forest (i j)
                   ;; The forest distances for the key roots I and J.  The
                   ;; table is indexed from the node before each leftmost
                   ;; leaf.
                   (let* ((li (aref lx i))
                          (lj (aref ly j))
                          (table (make-array (list (+ 2 (- i li)) (+ 2 (- j lj)))
                                             :initial-element 0)))
                     (loop for x from li to i
                           do (setf (aref table (1+ (- x li)) 0)
                                    (+ (aref table (- x li) 0) (delete-cost x))))
                     (loop for y from lj to j
                           do (setf (aref table 0 (1+ (- y lj)))
                                    (+ (aref table 0 (- y lj)) (insert-cost y))))
                     (loop for x from li to i
                           do (loop for y from lj to j
                                    do (let* ((a (+ (aref table (- x li) (1+ (- y lj)))
                                                    (delete-cost x)))
                                              (b (+ (aref table (1+ (- x li)) (- y lj))
                                                    (insert-cost y)))
                                              (whole (and (= (aref lx x) li) (= (aref ly y) lj)))
                                              (c (if whole
                                                     (+ (aref table (- x li) (- y lj))
                                                        (rename-cost x y))
                                                     (+ (aref table (- (aref lx x) li)
                                                              (- (aref ly y) lj))
                                                        (aref trees x y))))
                                              (best (min a b c)))
                                         (setf (aref table (1+ (- x li)) (1+ (- y lj))) best)
                                         (when whole
                                           (setf (aref trees x y) best)))))
                     table))
                 (backtrack (i j)
                   (let* ((li (aref lx i))
                          (lj (aref ly j))
                          (table (forest i j))
                          (x i)
                          (y j))
                     (flet ((at (x y)
                              (aref table (1+ (- x li)) (1+ (- y lj)))))
                       (loop while (or (>= x li) (>= y lj))
                             do (cond ((and (>= x li)
                                            (or (< y lj)
                                                (= (at x y) (+ (at (1- x) y) (delete-cost x)))))
                                       (decf x))
                                      ((or (< x li)
                                           (= (at x y) (+ (at x (1- y)) (insert-cost y))))
                                       (decf y))
                                      ((and (= (aref lx x) li) (= (aref ly y) lj))
                                       ;; Never the two roots above it all:
                                       ;; deleting the one of the base costs
                                       ;; nothing, and a deletion comes first.
                                       (push (cons (aref xs x) (aref ys y)) pairs)
                                       (decf x)
                                       (decf y))
                                      (t
                                       (backtrack x y)
                                       (setf x (1- (aref lx x))
                                             y (1- (aref ly y))))))))))
          (dolist (i (keyroots lx))
            (dolist (j (keyroots ly))
              (forest i j)))
          (backtrack n m)
          (values (aref trees n m) pairs))))))

(defun tree-edit-distance (a b)
  "The tree edit distance between the trees whose roots are the nodes A
and B, with unit costs: deleting or inserting a node costs 1, and
renaming one costs 0 when the two have the same kind and label and 1
otherwise."
  (values (zhang-shasha (list (occurrences a)) (list (occurrences b))
                        (constantly 1) (constantly 1)
                        (lambda (x y) (if (pairable-p x y) 0 1)))))

(defun match-exactly (base-gap target-gap)
  "Pair the occurrences of the gap by the exact tree edit distance.  An
occurrence that already has a partner can only be deleted or inserted,
and costs nothing; two occurrences can be paired only when they may be."
  (flet ((cost (occ) (if (occ-partner occ) 0 1)))
    (dolist (pair (nth-value 1 (zhang-shasha base-gap target-gap #'cost #'cost
                                             (lambda (x y)
                                               (and (null (occ-partner x))
                                                    (null (occ-partner y))
                                                    (pairable-p x y)
                                                    0)))))
      (pair (car pair) (cdr pair)))))

(defun match-by-similarity (base-gap target-gap context)
  "Pair the occurrences of a gap over the budget by SIMILARITY: each of
TARGET-GAP in order with the occurrence of BASE-GAP it is most similar
to, if the two may be paired and are at least as similar as the
threshold; the first such occurrence wins a tie.  Each pair is then
matched in turn.  What is left over is marked as forced."
  ;; No occurrence of TARGET-GAP has a partner when it is reached: they
  ;; are siblings, and matching a pair only pairs what is under it.
  (dolist (y target-gap)
    (let ((best nil)
          (best-similarity -1))
      (dolist (x base-gap)
        (when (and (null (occ-partner x)) (pairable-p x y))
          (let ((s (similarity (occ-node x) (occ-node y))))
            (when (and (>= s (getf context :threshold)) (> s best-similarity))
              (setf best x
                    best-similarity s)))))
      (when best
        (pair best y)
        (match-pair best y context))))
  (dolist (occ (append base-gap target-gap))
    (unless (occ-partner occ)
      (setf (occ-forced occ) t))))

(defun match-gap (base-gap target-gap context)
  "Pair what can be paired in one gap: the occurrences BASE-GAP and
TARGET-GAP, lists in order."
  (let ((level (getf context :level)))
    (match-runs target-gap base-gap level)
    (match-runs base-gap target-gap level)
    (let ((base-left (remove-if #'occ-partner base-gap))
          (target-left (remove-if #'occ-partner target-gap)))
      (when (and base-left target-left)
        (if (<= (+ (reduce #'+ base-left :key #'occ-size)
                   (reduce #'+ target-left :key #'occ-size))
                (getf context :budget))
            (match-exactly base-left target-left)
            (match-by-similarity base-left target-left context))))))

(defun match-pair (base target context)
  "Match the children of the partners BASE and TARGET, and go on down."
  (let* ((level (getf context :level))
         (xs (occ-children base))
         (ys (occ-children target))
         (aligned (align base target level)))
    (loop for (i . j) in aligned
          do (unless (occ-partner (aref xs i))
               (pair-subtrees (aref xs i) (aref ys j))))
    ;; Equal children left over, wherever they are.
    (loop for y across ys
          do (unless (occ-partner y)
               (let ((x (find-if (lambda (x)
                                   (and (null (occ-partner x))
                                        (level-equal-p level (occ-node x) (occ-node y))))
                                 xs)))
                 (when x
                   (pair-subtrees x y)))))
    ;; The gaps between the aligned children.
    (loop for (i0 . j0) in (cons '(-1 . -1) aligned)
          for (i1 . j1) in (append aligned (list (cons (length xs) (length ys))))
          do (match-gap (loop for i from (1+ i0) below i1
                              unless (occ-partner (aref xs i)) collect (aref xs i))
                        (loop for j from (1+ j0) below j1
                              unless (occ-partner (aref ys j)) collect (aref ys j))
                        context))))

(defun match-trees (base target &key (min-size 2) (threshold 1/2) (budget 64) (level 1) key)
  "Match the trees whose roots are the nodes BASE and TARGET.  Two values:
the occurrence of the root of each, with partners set on the occurrences
that were paired.  KEY, when not NIL, is a function of a node that gives
the children of the roots their keys."
  (let ((base-root (occurrences base))
        (target-root (occurrences target))
        (context (list :threshold threshold :budget budget :level level)))
    (when (pairable-p base-root target-root)
      (pair base-root target-root)
      (let ((keyed (and key (match-keys base-root target-root key))))
        (match-identical base-root target-root min-size level)
        (loop for (x . y) in keyed
              do (match-pair x y context)))
      (match-pair base-root target-root context))
    (values base-root target-root)))

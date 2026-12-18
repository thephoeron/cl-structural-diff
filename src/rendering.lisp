;;;; src/rendering.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The marker tree: RENDER-MARKERS shows an edit script on the tree it
;;;; was made against as one Lisp object, the base and the target merged,
;;;; with a marker wherever something changed.  A marker prints as:
;;;;
;;;;   {+ x}          x is inserted
;;;;   {- x}          x is deleted
;;;;   {x => y}       x is replaced by y
;;;;   {<1 x}         x moves away from here, as move 1
;;;;   {>1 x}         move 1 lands here, as x
;;;;   {wrap x}       x is a node put around some nodes that were here
;;;;   {unwrap x}     x is a node taken away, its children left in its place
;;;;   {instance C p} an instance of class C, with parts p
;;;;
;;;; The moves of a wrap or an unwrap are not marked: a wrap shows the
;;;; nodes it takes in inside it, where they end up, and an unwrap shows
;;;; them inside it, where they were.  An instance is shown as a marker
;;;; because it can't be made from its parts without knowing how.
;;;;
;;;; The tree has to be one the in-memory front end can make back into an
;;;; object (see OBJECT-FROM-NODE).

(in-package #:cl-structural-diff/rendering)

;;; The keyword constructor is there for #S: a structure prints readably
;;; only with one (CLHS 2.4.8.13), and CLISP will not print it otherwise.
(defstruct (marker (:constructor make-marker (kind number parts))
                   (:constructor make-marker-from-keys)
                   (:copier nil) (:predicate nil))
  "A change in a marker tree.  KIND is :insert, :delete, :replace,
:move-from, :move-to, :wrap, :unwrap or :instance.  NUMBER is the number
of a move, and NIL for any other marker.  PARTS is a list: the object
inserted, deleted, moved, wrapped or unwrapped; the object replaced and
the one that takes its place; or, for an instance, the name of its class
and then its parts."
  kind number parts)

(defmethod print-object ((marker marker) stream)
  (if *print-readably*
      (call-next-method)
      (let ((parts (marker-parts marker))
            (number (marker-number marker)))
        (ecase (marker-kind marker)
          (:insert (format stream "{+ ~S}" (first parts)))
          (:delete (format stream "{- ~S}" (first parts)))
          (:replace (format stream "{~S => ~S}" (first parts) (second parts)))
          (:move-from (format stream "{<~D ~S}" number (first parts)))
          (:move-to (format stream "{>~D ~S}" number (first parts)))
          (:wrap (format stream "{wrap ~S}" (first parts)))
          (:unwrap (format stream "{unwrap ~S}" (first parts)))
          (:instance (format stream "{instance ~S~{ ~S~}}" (first parts) (rest parts))))))
  marker)

(defun object (node parts)
  "The object the node NODE stands for, with PARTS for its children."
  (if (eq (node-kind node) :instance)
      (make-marker :instance nil (cons (node-label node) parts))
      (object-from-parts (node-kind node) (node-label node) parts nil)))

(defun plain (node)
  "The object the tree whose root is NODE stands for, with no changes."
  (object node (map 'list #'plain (node-children node))))

(defun render-markers (base script)
  "The marker tree of SCRIPT, an edit script or a list of edits, on the
tree whose root is the node BASE: the base and the target merged into one
Lisp object, with a marker for each change.  The moves are numbered in
the order of the script.  An error of type EDIT-ERROR is signalled when
the edits don't fit BASE, as by APPLY-EDITS, and one of type
STRUCTURAL-DIFF-TYPE-ERROR when a node is of a kind the in-memory front
end does not make."
  (check-node base)
  (let ((edits (edit-list script))
        (numbers (make-hash-table :test 'eq))
        (count 0))
    (dolist (edit edits)
      (when (and (eq (edit-kind edit) :move) (null (edit-shape edit)))
        (setf (gethash edit numbers) (incf count))))
    (multiple-value-bind (root removed landings) (prepare base edits)
      (labels ((landed (key)
                 (loop for edit in (gethash key landings)
                       append (if (eq (edit-kind edit) :insert)
                                  (list (make-marker (if (eq (edit-shape edit) :wrap) :wrap :insert)
                                                     nil
                                                     (list (from-tree edit (edit-tree edit) '()))))
                                  (let ((moved (from-base (occ-at root (edit-path edit)))))
                                    (case (edit-shape edit)
                                      (:wrap (list moved))
                                      (:unwrap '())
                                      (t (list (make-marker :move-to (gethash edit numbers)
                                                            (list moved)))))))))
               (child (occ)
                 (let ((edit (gethash occ removed)))
                   (if (null edit)
                       (list (from-base occ))
                       (ecase (edit-kind edit)
                         (:replace
                          (list (make-marker :replace nil (list (plain (occ-node occ))
                                                                (plain (edit-tree edit))))))
                         (:move
                          (case (edit-shape edit)
                            (:wrap '())
                            (:unwrap (list (from-base occ)))
                            (t (list (make-marker :move-from (gethash edit numbers)
                                                  (list (plain (occ-node occ))))))))
                         (:delete
                          (list (make-marker (if (eq (edit-shape edit) :unwrap) :unwrap :delete)
                                             nil (list (from-base occ)))))))))
               (from-base (occ)
                 (let ((children (occ-children occ)))
                   (object (occ-node occ)
                           (loop for gap from 0 to (length children)
                                 append (landed (list :at occ gap))
                                 when (< gap (length children))
                                   append (child (aref children gap))))))
               (from-tree (insert node path)
                 (let ((children (node-children node)))
                   (object node
                           (loop for gap from 0 to (length children)
                                 append (landed (list :in insert path gap))
                                 when (< gap (length children))
                                   collect (from-tree insert (aref children gap)
                                                      (append path (list gap))))))))
        (let ((replacement (gethash root removed)))
          (if replacement
              (make-marker :replace nil (list (plain base) (plain (edit-tree replacement))))
              (from-base root)))))))

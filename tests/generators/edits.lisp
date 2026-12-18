;;;; tests/generators/edits.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Random edits to trees.  An edit is described by plain data:
;;;;
;;;;   (:replace path tree)        the node at PATH becomes TREE
;;;;   (:insert path index tree)   TREE becomes child INDEX of the node at PATH
;;;;   (:delete path)              the node at PATH goes
;;;;   (:move path to index)       the node at PATH is taken out, and then
;;;;                               becomes child INDEX of the node at TO
;;;;   (:wrap path)                the node at PATH becomes a list of itself
;;;;   (:unwrap path)              the children of the node at PATH take its place
;;;;
;;;; A path is a list of child indexes from the root, as TREE-PATHS gives
;;;; them.  Every path is a path in the tree the edit is applied to, except
;;;; the TO of a move, which is a path in that tree with the moved node
;;;; taken out.  In a list of edits, each is applied to the result of the
;;;; one before.
;;;;
;;;; EDITED-TREE applies a description, and RANDOM-EDIT picks one that fits a
;;;; tree and applies it.  No edit changes the tree it is given: the result
;;;; is a new tree that may share the parts that stayed.  Children are only
;;;; added to and taken from proper lists and vectors, never dotted lists,
;;;; so a dotted list keeps its tail.

(in-package #:cl-structural-diff/generators)

(defun rebuild (tree children)
  "A new tree of the shape of TREE with CHILDREN, a list, as its children.
For a dotted list the last child is the tail."
  (case (tree-shape tree)
    (:vector (coerce children 'simple-vector))
    (:dotted (append (butlast children) (first (last children))))
    (t (copy-list children))))

(defun update (tree path function)
  "A new tree like TREE, with the node at PATH replaced by what FUNCTION
returns for it."
  (if (null path)
      (funcall function tree)
      (let ((children (tree-children tree)))
        (setf (nth (first path) children)
              (update (nth (first path) children) (rest path) function))
        (rebuild tree children))))

(defun update-children (tree path function)
  "A new tree like TREE, in which the node at PATH has the children that
FUNCTION returns for the list of its children."
  (update tree path
          (lambda (parent)
            (rebuild parent (funcall function (tree-children parent))))))

(defun edited-tree (tree edit)
  "The tree that the edit described by EDIT makes of TREE.  TREE is not
changed.  An edit of a kind that is not known is an error."
  (destructuring-bind (kind path &rest arguments) edit
    (let ((parent (butlast path))
          (place (first (last path))))
      (case kind
        (:replace
         (update tree path (constantly (first arguments))))
        (:insert
         (update-children tree path
                          (lambda (children)
                            (append (subseq children 0 (first arguments))
                                    (list (second arguments))
                                    (subseq children (first arguments))))))
        (:delete
         (update-children tree parent
                          (lambda (children)
                            (append (subseq children 0 place)
                                    (subseq children (1+ place))))))
        (:move
         (edited-tree (edited-tree tree (list :delete path))
                    (list :insert (first arguments) (second arguments)
                          (tree-ref tree path))))
        (:wrap
         (update tree path #'list))
        (:unwrap
         (update-children tree parent
                          (lambda (children)
                            (append (subseq children 0 place)
                                    (tree-children (nth place children))
                                    (subseq children (1+ place))))))
        (t
         (error "~S is not an edit this generator knows." edit))))))

(defun container-paths (tree)
  "The paths of the nodes of TREE that can take and lose children: its
proper lists and its vectors.  They come in the order of TREE-PATHS."
  (remove-if-not (lambda (path)
                   (member (tree-shape (tree-ref tree path)) '(:list :vector)))
                 (tree-paths tree)))

(defun member-paths (tree)
  "The paths of the nodes of TREE that are children of a proper list or of
a vector.  They come in the order of TREE-PATHS."
  (let ((containers (container-paths tree)))
    (remove-if-not (lambda (path)
                     (and path
                          (member (butlast path) containers :test #'equal)))
                   (tree-paths tree))))

(defun random-edit (rng tree size)
  "Apply one random edit to TREE.  Two values: the new tree, and the
description of the edit, which EDITED-TREE applies to TREE to the same
effect.  A tree that an edit brings in has at most SIZE nodes.  The kind
of edit is drawn first; when TREE has no place for an edit of that kind, a
node is replaced instead.  TREE is not changed."
  (let* ((containers (container-paths tree))
         (members (member-paths tree))
         (nested (remove-if-not (lambda (path)
                                  (member path containers :test #'equal))
                                members))
         (kind (aref #(:replace :insert :delete :move :wrap :unwrap) (rng-below rng 6))))
    (flet ((pick (list)
             (nth (rng-below rng (length list)) list))
           (places (tree path)
             (1+ (length (tree-children (tree-ref tree path))))))
      (let ((edit (case kind
                    (:insert
                     (and containers
                          (let ((path (pick containers)))
                            (list :insert path (rng-below rng (places tree path))
                                  (random-tree rng size)))))
                    (:delete
                     (and members
                          (list :delete (pick members))))
                    (:move
                     (and members
                          (let* ((path (pick members))
                                 (without (edited-tree tree (list :delete path)))
                                 (to (pick (container-paths without))))
                            (list :move path to (rng-below rng (places without to))))))
                    (:wrap
                     (list :wrap (pick (cons '() members))))
                    (:unwrap
                     (and nested
                          (list :unwrap (pick nested))))
                    (t
                     nil))))
        (unless edit
          (setf edit (list :replace (pick (cons '() members)) (random-tree rng size))))
        (values (edited-tree tree edit) edit)))))

(defun random-edits (rng tree count size)
  "Apply COUNT random edits to TREE, one after the other.  Two values: the
last tree, and the list of the descriptions in order, each of which
describes an edit to the tree the one before it made.  A tree that an edit
brings in has at most SIZE nodes.  TREE is not changed."
  (let ((edits '()))
    (dotimes (index count)
      (multiple-value-bind (next edit) (random-edit rng tree size)
        (setf tree next)
        (push edit edits)))
    (values tree (reverse edits))))

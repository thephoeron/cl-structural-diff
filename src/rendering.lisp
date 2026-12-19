;;;; src/rendering.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The marker tree: RENDER-MARKERS shows an edit script on the tree it
;;;; was made against as one Lisp object, the base and the target merged,
;;;; with a marker wherever something changed, under a head that names the
;;;; definition and the level:
;;;;
;;;;   (:diff :definition d :level 1 :tree tree)
;;;;
;;;; A marker prints as:
;;;;
;;;;   {+ x}          x is inserted
;;;;   {- x}          x is deleted
;;;;   {x => y}       x is replaced by y
;;;;   {<1 x}         x moves away from here, as move 1
;;;;   {>1 x}         move 1 lands here, as x
;;;;   {wrap x}       x is a node put around some nodes that were here
;;;;   {unwrap x}     x is a node taken away, its children left in its place
;;;;   {comment a => b}  the comments a, before the next node or at the end
;;;;                  of a list, are now b
;;;;   {layout x}     only the white space around x changed
;;;;   {instance C p} an instance of class C, with parts p
;;;;
;;;; Each kind of change comes from the description of the diff
;;;; (src/description.lisp), so the marker tree shows what the other
;;;; output targets show.  A tree of source is shown with each token as a
;;;; SOURCE-TOKEN and each form a list can't show as a SOURCE-FORM, which
;;;; print as the text they stand for: no symbol is interned.

(in-package #:cl-structural-diff/rendering)

;;; The keyword constructor is there for #S: a structure prints readably
;;; only with one (CLHS 2.4.8.13), and CLISP will not print it otherwise.
(defstruct (marker (:constructor make-marker (kind number parts))
                   (:constructor make-marker-from-keys)
                   (:copier nil) (:predicate nil))
  "A change in a marker tree.  KIND is :insert, :delete, :replace,
:move-from, :move-to, :wrap, :unwrap, :comment, :layout or :instance.
NUMBER is the number of a move, and NIL for any other marker.  PARTS is a
list: the object inserted, deleted, moved, wrapped, unwrapped or whose
layout changed; the object replaced and the one that takes its place;
the old comments and the new, as strings; or, for an instance, the name
of its class and then its parts."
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
          (:comment (format stream "{comment ~S => ~S}" (first parts) (second parts)))
          (:layout (format stream "{layout~{ ~S~}}" parts))
          (:instance (format stream "{instance ~S~{ ~S~}}" (first parts) (rest parts))))))
  marker)

(defstruct (source-token (:constructor make-source-token (text))
                         (:constructor make-source-token-from-keys)
                         (:copier nil) (:predicate nil))
  "A token, a string, a character or opaque text of source in a marker
tree: it prints as TEXT, the text as written."
  text)

(defmethod print-object ((token source-token) stream)
  (if *print-readably*
      (call-next-method)
      (write-string (source-token-text token) stream))
  token)

(defstruct (source-form (:constructor make-source-form (prefix parts suffix))
                        (:constructor make-source-form-from-keys)
                        (:copier nil) (:predicate nil))
  "A form of source in a marker tree that a list can't show, such as a
vector, 'x or #+f x: it prints as PREFIX, then its PARTS with a space
between each two, then SUFFIX."
  prefix parts suffix)

(defmethod print-object ((form source-form) stream)
  (if *print-readably*
      (call-next-method)
      (format stream "~A~{~S~^ ~}~A"
              (source-form-prefix form) (source-form-parts form) (source-form-suffix form)))
  form)

(defun source-object (node parts)
  "The object a node of source, NODE, stands for, with PARTS for its
children."
  (let ((label (node-label node)))
    (case (node-kind node)
      ((:source :list) parts)
      (:dotted-list (make-source-form "(" (append (butlast parts)
                                                  (list (make-source-token "."))
                                                  (last parts))
                                      ")"))
      (:vector (make-source-form label parts ")"))
      ((:symbol :number :string :character :bit-vector :label-reference :opaque)
       (make-source-token label))
      (t (make-source-form label parts "")))))

(defun object (node parts source-p)
  "The object the node NODE stands for, with PARTS for its children: a
tree of source when SOURCE-P is true, and otherwise what the in-memory
front end makes."
  (cond (source-p (source-object node parts))
        ((eq (node-kind node) :instance)
         (make-marker :instance nil (cons (node-label node) parts)))
        (t (object-from-parts (node-kind node) (node-label node) parts nil))))

(defun plain (node source-p)
  "The object the tree whose root is NODE stands for, with no changes."
  (object node (map 'list (lambda (child) (plain child source-p)) (node-children node)) source-p))

(defun comment-text (pieces)
  "The comments of PIECES, pieces of trivia, one to a line."
  (format nil "~{~A~^~%~}" (loop for (kind text) in pieces
                                 when (member kind '(:comment :block-comment))
                                   collect text)))

(defun trivia-markers (old new)
  "Markers for the change of the trivia OLD to NEW of a node, as three
values: the markers that go before the node, whether its layout alone
changed there, and the markers that go at the end of its children."
  (let ((before '())
        (layout nil)
        (end '()))
    (dolist (part '(:before :dot :end))
      (let ((a (getf old part))
            (b (getf new part)))
        (unless (equal a b)
          (cond ((not (layout-only-p a b))
                 (let ((marker (make-marker :comment nil (list (comment-text a) (comment-text b)))))
                   (if (eq part :before)
                       (push marker before)
                       (push marker end))))
                ((eq part :before) (setf layout t))
                (t (push (make-marker :layout nil '()) end))))))
    (values before layout (nreverse end))))

(defun render-markers (base script &key trivia)
  "The marker tree of SCRIPT, an edit script or a list of edits, on the
tree BASE, a node or for source a string: the base and the target merged
into one Lisp object, with a marker for each change, under a head that
names the definition and the level, (:DIFF :DEFINITION d :LEVEL l :TREE
tree).  The moves are numbered as the text view numbers them.  A tree of
source shows its tokens and its forms as written; the changes of its
comments and its layout show only when TRIVIA is true.  An error of type
EDIT-ERROR is signalled when the edits don't fit BASE, as by APPLY-EDITS,
and one of type STRUCTURAL-DIFF-TYPE-ERROR when BASE is neither a node
nor a string, or a node is of a kind the in-memory front end does not
make."
  (let* ((description (describe-diff base script))
         (source-p (description-source-p description))
         (base (description-base description))
         (table (description-table description)))
    (multiple-value-bind (root removed landings retrivia)
        (prepare base (description-edits description))
      (labels ((kind (edit) (change-kind (gethash edit table)))
               (number (edit) (second (change-group (gethash edit table))))
               (with-trivia (occ object)
                 ;; OBJECT, the object of the node at OCC, after the
                 ;; markers of its comments and in that of its layout, when
                 ;; they are asked for: a list.
                 (let ((edit (gethash occ retrivia)))
                   (if (and trivia edit)
                       (multiple-value-bind (before layout)
                           (trivia-markers (node-trivia (occ-node occ)) (edit-tree edit))
                         (append before
                                 (list (if layout (make-marker :layout nil (list object)) object))))
                       (list object))))
               (end-markers (occ)
                 (let ((edit (gethash occ retrivia)))
                   (and trivia edit
                        (nth-value 2 (trivia-markers (node-trivia (occ-node occ)) (edit-tree edit))))))
               (landed (key)
                 (loop for edit in (gethash key landings)
                       append (if (eq (edit-kind edit) :insert)
                                  (list (make-marker (if (eq (kind edit) :wrap) :wrap :insert)
                                                     nil
                                                     (list (from-tree edit (edit-tree edit) '()))))
                                  (let ((occ (occ-at root (edit-path edit))))
                                    (case (kind edit)
                                      (:wrap (with-trivia occ (from-base occ)))
                                      (:unwrap '())
                                      (t (let ((objects (with-trivia occ (from-base occ))))
                                           (append (butlast objects)
                                                   (list (make-marker :move-to (number edit)
                                                                      (last objects)))))))))))
               (child (occ)
                 (let ((edit (gethash occ removed)))
                   (if (null edit)
                       (with-trivia occ (from-base occ))
                       (ecase (edit-kind edit)
                         (:replace
                          (list (make-marker :replace nil (list (plain (occ-node occ) source-p)
                                                                (plain (edit-tree edit) source-p)))))
                         (:move
                          (case (kind edit)
                            (:wrap '())
                            (:unwrap (with-trivia occ (from-base occ)))
                            (t (list (make-marker :move-from (number edit)
                                                  (list (plain (occ-node occ) source-p)))))))
                         (:delete
                          (list (make-marker (if (eq (kind edit) :unwrap) :unwrap :delete)
                                             nil (list (from-base occ)))))))))
               (from-base (occ)
                 (let ((children (occ-children occ)))
                   (object (occ-node occ)
                           (append (loop for gap from 0 to (length children)
                                         append (landed (list :at occ gap))
                                         when (< gap (length children))
                                           append (child (aref children gap)))
                                   (end-markers occ))
                           source-p)))
               (from-tree (insert node path)
                 (let ((children (node-children node)))
                   (object node
                           (loop for gap from 0 to (length children)
                                 append (landed (list :in insert path gap))
                                 when (< gap (length children))
                                   collect (from-tree insert (aref children gap)
                                                      (append path (list gap))))
                           source-p))))
        (let ((replacement (gethash root removed)))
          (list :diff
                :definition (description-definition description)
                :level (description-level description)
                :tree (if replacement
                          (make-marker :replace nil (list (plain base source-p)
                                                          (plain (edit-tree replacement) source-p)))
                          (let ((objects (with-trivia root (from-base root))))
                            ;; The comments that open a file come first
                            ;; among its top-level forms.
                            (if (rest objects)
                                (append (butlast objects) (car (last objects)))
                                (first objects))))))))))

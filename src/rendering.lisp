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
:move-from, :move-to, :wrap, :unwrap, :comment, :layout or :instance,
and in the marker tree of a merge also :conflict.  NUMBER is the number
of a move or of a conflict, and NIL for any other marker.  PARTS is a
list: the object inserted, deleted, moved, wrapped, unwrapped or whose
layout changed; the object replaced and the one that takes its place;
the old comments and the new, as strings; for an instance, the name of
its class and then its parts; or for a conflict, the list of the objects
the merge keeps there, then our text and their text.  SIDE is, in the
marker tree of a merge, the side the change came from: :ours, :theirs or
:both."
  kind number parts (side nil))

(setf (documentation 'marker-kind 'function)
      "The kind of a MARKER: :INSERT, :DELETE, :REPLACE, :MOVE-FROM, :MOVE-TO,
:WRAP, :UNWRAP, :COMMENT, :LAYOUT, :INSTANCE or, in a merge, :CONFLICT."
      (documentation 'marker-number 'function)
      "The number of a move or a conflict, of a MARKER, or NIL."
      (documentation 'marker-parts 'function)
      "The parts of a MARKER: the objects it shows, as its kind says."
      (documentation 'marker-side 'function)
      "In the marker tree of a merge, the side a MARKER's change came from,
:OURS, :THEIRS or :BOTH; NIL in a diff.")

(defun side-letter (side)
  "The letter that names SIDE in a view of a merge: o for ours, t for
theirs and b for both, or NIL."
  (case side (:ours "o") (:theirs "t") (:both "b")))

(defmethod print-object ((marker marker) stream)
  (if *print-readably*
      (call-next-method)
      (let ((parts (marker-parts marker))
            (number (marker-number marker))
            (side (side-letter (marker-side marker))))
        (ecase (marker-kind marker)
          (:insert (format stream "{+~@[~A~] ~S}" side (first parts)))
          (:delete (format stream "{-~@[~A~] ~S}" side (first parts)))
          (:replace (format stream "{~@[~A ~]~S => ~S}" side (first parts) (second parts)))
          (:move-from (format stream "{<~D~@[~A~] ~S}" number side (first parts)))
          (:move-to (format stream "{>~D~@[~A~] ~S}" number side (first parts)))
          (:wrap (format stream "{wrap~@[ ~A~] ~S}" side (first parts)))
          (:unwrap (format stream "{unwrap~@[ ~A~] ~S}" side (first parts)))
          (:comment (format stream "{comment~@[ ~A~] ~S => ~S}" side (first parts) (second parts)))
          (:layout (format stream "{layout~@[ ~A~]~{ ~S~}}" side parts))
          (:conflict (format stream "{?~D~{ ~S~} |ours ~A |theirs ~A}"
                             number (first parts)
                             (string-right-trim '(#\Linefeed #\Return) (second parts))
                             (string-right-trim '(#\Linefeed #\Return) (third parts))))
          (:instance (format stream "{instance ~S~{ ~S~}}" (first parts) (rest parts))))))
  marker)

(defstruct (source-token (:constructor make-source-token (text))
                         (:constructor make-source-token-from-keys)
                         (:copier nil) (:predicate nil))
  "A token, a string, a character or opaque text of source in a marker
tree: it prints as TEXT, the text as written."
  text)

(setf (documentation 'source-token-text 'function)
      "The text of a SOURCE-TOKEN, as written.")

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

(setf (documentation 'source-form-prefix 'function)
      "The text a SOURCE-FORM prints before its parts."
      (documentation 'source-form-parts 'function)
      "The parts of a SOURCE-FORM, printed with a space between each two."
      (documentation 'source-form-suffix 'function)
      "The text a SOURCE-FORM prints after its parts.")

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
  (let ((description (describe-diff base script)))
    (list :diff
          :definition (description-definition description)
          :level (description-level description)
          :tree (marker-tree description trivia))))

(defun marker-tree (description trivia &optional root-hook)
  "The tree of the marker tree of DESCRIPTION, with the markers of
comments and layout when TRIVIA is true, each marker naming the side its
change came from when DESCRIPTION is that of a merge.  ROOT-HOOK, when
given, is called with the parts of the root of a tree of source, a list
of (objects . key), the key (:node node) for a node of the base and
(:edit edit) for what an edit lands there, and returns the objects of the
root: the marker tree of a merge puts its conflicts there."
  (let* ((source-p (description-source-p description))
         (base (description-base description))
         (table (description-table description)))
    (multiple-value-bind (root removed landings retrivia)
        (prepare base (description-edits description))
      (labels ((kind (edit) (change-kind (gethash edit table)))
               (number (edit) (second (change-group (gethash edit table))))
               (sided (edit markers)
                 ;; MARKERS, each with the side the change of EDIT came
                 ;; from.
                 (let* ((change (gethash edit table))
                        (side (and change (change-side change))))
                   (dolist (marker markers markers)
                     (setf (marker-side marker) side))))
               (mark (edit kind number parts)
                 (first (sided edit (list (make-marker kind number parts)))))
               (with-trivia (occ object)
                 ;; OBJECT, the object of the node at OCC, after the
                 ;; markers of its comments and in that of its layout, when
                 ;; they are asked for: a list.
                 (let ((edit (gethash occ retrivia)))
                   (if (and trivia edit)
                       (multiple-value-bind (before layout)
                           (trivia-markers (node-trivia (occ-node occ)) (edit-tree edit))
                         (append (sided edit before)
                                 (list (if layout (mark edit :layout nil (list object)) object))))
                       (list object))))
               (end-markers (occ)
                 (let ((edit (gethash occ retrivia)))
                   (and trivia edit
                        (sided edit (nth-value 2 (trivia-markers (node-trivia (occ-node occ))
                                                                 (edit-tree edit)))))))
               (lands (edit)
                 ;; The objects of what EDIT lands.
                 (if (eq (edit-kind edit) :insert)
                     (list (mark edit (if (eq (kind edit) :wrap) :wrap :insert)
                                 nil
                                 (list (from-tree edit (edit-tree edit) '()))))
                     (let ((occ (occ-at root (edit-path edit))))
                       (case (kind edit)
                         (:wrap (with-trivia occ (from-base occ)))
                         (:unwrap '())
                         (t (let ((objects (with-trivia occ (from-base occ))))
                              (append (butlast objects)
                                      (list (mark edit :move-to (number edit) (last objects))))))))))
               (child (occ)
                 (let ((edit (gethash occ removed)))
                   (if (null edit)
                       (with-trivia occ (from-base occ))
                       (ecase (edit-kind edit)
                         (:replace
                          (list (mark edit :replace nil (list (plain (occ-node occ) source-p)
                                                              (plain (edit-tree edit) source-p)))))
                         (:move
                          (case (kind edit)
                            (:wrap '())
                            (:unwrap (with-trivia occ (from-base occ)))
                            (t (list (mark edit :move-from (number edit)
                                           (list (plain (occ-node occ) source-p)))))))
                         (:delete
                          (list (mark edit (if (eq (kind edit) :unwrap) :unwrap :delete)
                                      nil (list (from-base occ)))))))))
               (elements (occ)
                 ;; The children of OCC, and what lands among them, each
                 ;; as (objects . key).
                 (let ((children (occ-children occ)))
                   (loop for gap from 0 to (length children)
                         append (loop for edit in (gethash (list :at occ gap) landings)
                                      collect (cons (lands edit) (list :edit edit)))
                         when (< gap (length children))
                           collect (cons (child (aref children gap))
                                         (list :node (occ-node (aref children gap)))))))
               (from-base (occ)
                 (object (occ-node occ)
                         (append (if (and root-hook (eq occ root))
                                     (funcall root-hook (elements occ))
                                     (loop for (objects) in (elements occ)
                                           append objects))
                                 (end-markers occ))
                         source-p))
               (from-tree (insert node path)
                 (let ((children (node-children node)))
                   (object node
                           (loop for gap from 0 to (length children)
                                 append (loop for edit in (gethash (list :in insert path gap) landings)
                                              append (lands edit))
                                 when (< gap (length children))
                                   collect (from-tree insert (aref children gap)
                                                      (append path (list gap))))
                           source-p))))
        (let ((replacement (gethash root removed)))
          (if replacement
              (mark replacement :replace nil (list (plain base source-p)
                                                   (plain (edit-tree replacement) source-p)))
              (let ((objects (with-trivia root (from-base root))))
                ;; The comments that open a file come first among its
                ;; top-level forms.
                (if (rest objects)
                    (append (butlast objects) (car (last objects)))
                    (first objects)))))))))

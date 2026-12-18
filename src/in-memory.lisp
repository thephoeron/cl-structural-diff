;;;; src/in-memory.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The in-memory front end: NODE-FROM-OBJECT makes a tree of nodes from a
;;;; Lisp object.
;;;;
;;;;   object                          kind           label        children
;;;;   NIL                             :list          none         none
;;;;   a proper list                   :list          none         its elements
;;;;   a dotted list                   :dotted-list   none         its elements, then its tail
;;;;   a string                        :string        a copy       none
;;;;   any other vector                :vector        none         its elements
;;;;   a symbol other than NIL         :symbol        the symbol   none
;;;;   a number                        :number        the number   none
;;;;   a character                     :character     the character none
;;;;   an object OBJECT-PARTS opens    :instance      the name of its class   its parts
;;;;   any other object                :object        the object   none
;;;;
;;;; A node of kind :object is a leaf, and its label is compared by the
;;;; test the caller gives.  The generic function OBJECT-PARTS opens up a
;;;; class: a method on it says what the parts of an instance are, and the
;;;; instance then becomes a node with those parts as children.
;;;;
;;;; A list is walked along its conses in a loop, and so is a vector, so a
;;;; very long one does not use up the stack.  The walk does recurse on
;;;; nesting: once for each list inside a list, vector inside a vector, and
;;;; so on.
;;;;
;;;; A circular structure can't be made into a tree and is an error.  The
;;;; walk keeps the conses, vectors and opened objects it is inside of in a
;;;; table, and reaching one of them again is what circular means.  Reaching
;;;; an object a second time from outside it is only sharing, which is
;;;; fine: the tree then holds that part twice.

(in-package #:cl-structural-diff/in-memory)

(defgeneric object-parts (object)
  (:documentation "The parts of OBJECT, for NODE-FROM-OBJECT.  It returns two values: a
proper list or a vector of the parts, in order, and true if OBJECT is to
be opened up.  When the second value is true OBJECT becomes a node of kind
:instance whose label is the name of the class of OBJECT and whose
children are made from the parts.  When it is false OBJECT is a leaf.  The
default method returns false, so a class is a leaf until a method opens it.
The function is called only for objects that are not lists, vectors,
symbols, numbers or characters.")
  (:method ((object t))
    (values '() nil)))

(defun node-from-object (object &key (test #'eql))
  "A tree of nodes made from OBJECT: see the table at the top of
src/in-memory.lisp, or docs/in-memory.md, for the kind of node each object
gives.  TEST compares objects that are leaves of kind :object; it is a
function of two such objects that returns true if they are the same, and
EQL by default.  Nothing of OBJECT is changed, and the tree shares nothing
with it that can change except the objects that are labels.  An error of
type CIRCULAR-STRUCTURE-ERROR is signalled if OBJECT contains itself."
  (let ((inside (make-hash-table :test 'eq)))
    (labels ((enter (object)
               (when (gethash object inside)
                 (error 'circular-structure-error :object object))
               (setf (gethash object inside) t))
             (leave (object)
               (remhash object inside))
             (from-list (list)
               ;; Each cons of the list is entered when the walk comes to
               ;; it, so a part of an element may share a later cons of the
               ;; list.  They are all left together at the end.
               (let ((children '())
                     (kind :list)
                     (rest list))
                 (loop while (consp rest)
                       do (enter rest)
                          (push (from (car rest)) children)
                          (setf rest (cdr rest)))
                 (when rest
                   (push (from rest) children)
                   (setf kind :dotted-list))
                 (loop for cell on list
                       do (leave cell))
                 (make-node kind :children (nreverse children))))
             (from-vector (vector)
               (enter vector)
               (let ((children (map 'list #'from vector)))
                 (leave vector)
                 (make-node :vector :children children)))
             (from-other (object)
               (multiple-value-bind (parts opened) (object-parts object)
                 (cond (opened
                        (enter object)
                        (let ((children (map 'list #'from parts)))
                          (leave object)
                          (make-node :instance :label (class-name (class-of object))
                                               :children children)))
                       (t
                        (make-node :object :label object :label-test test)))))
             (from (object)
               (typecase object
                 (list (from-list object))
                 (symbol (make-node :symbol :label object))
                 (number (make-node :number :label object))
                 (character (make-node :character :label object))
                 (string (make-node :string :label (copy-seq object)))
                 (vector (from-vector object))
                 (t (from-other object)))))
      (from object))))

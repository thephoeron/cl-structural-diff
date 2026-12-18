;;;; src/in-memory.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The in-memory front end: NODE-FROM-OBJECT makes a tree of nodes from a
;;;; Lisp object, and OBJECT-FROM-NODE makes the object back from the tree.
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
;;;; walk keeps the lists, vectors and opened objects it is inside of in a
;;;; table, and reaching one of them again is what circular means.  A list
;;;; is in the table by its first cons only.  A list whose own tail comes
;;;; back to one of its conses is found without the table, by a mark that
;;;; the walk leaves behind at longer and longer intervals (Brent's way of
;;;; finding a cycle).  Reaching an object a second time from outside it is
;;;; only sharing, which is fine: the tree then holds that part twice.
;;;;
;;;; The table never holds every cons of a list, because a table of the
;;;; conses of one long list was seen to take time that grows with the
;;;; square of its length on ABCL 1.9.2.  With the first cons only, an
;;;; element that holds a later cons of its own list is still found: the
;;;; walk from that cons comes to the same element again and to the same
;;;; cons a second time, which is then in the table.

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
             (cycle-start (list length)
               ;; The tail of LIST runs into a cycle of LENGTH conses.  Two
               ;; walkers LENGTH conses apart meet at the cons where the
               ;; cycle starts, which is the first cons the tail comes
               ;; back to.
               (let ((ahead (nthcdr length list)))
                 (loop until (eq list ahead)
                       do (setf list (cdr list)
                                ahead (cdr ahead)))
                 list))
             (from-list (list)
               ;; LIST is a cons, and the list is in the table by that
               ;; cons.  MARK is a cons the walk has passed, and STEPS
               ;; counts the conses since: coming to MARK again means the
               ;; tail has come round in STEPS conses.  MARK moves up to
               ;; the walk each time STEPS reaches LIMIT, and LIMIT
               ;; doubles, so a cycle of any length is found in a number
               ;; of steps in proportion to the conses there are.
               (enter list)
               (let ((children '())
                     (kind :list)
                     (rest list)
                     (mark list)
                     (steps 0)
                     (limit 1))
                 (loop while (consp rest)
                       do (push (from (car rest)) children)
                          (setf rest (cdr rest))
                          (incf steps)
                          (cond ((eq rest mark)
                                 (error 'circular-structure-error
                                        :object (cycle-start list steps)))
                                ((= steps limit)
                                 (setf mark rest
                                       steps 0
                                       limit (* 2 limit)))))
                 (when rest
                   (push (from rest) children)
                   (setf kind :dotted-list))
                 (leave list)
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
                 (null (make-node :list))
                 (cons (from-list object))
                 (symbol (make-node :symbol :label object))
                 (number (make-node :number :label object))
                 (character (make-node :character :label object))
                 (string (make-node :string :label (copy-seq object)))
                 (vector (from-vector object))
                 (t (from-other object)))))
      (from object))))

;;; Back from nodes to objects.

(defun object-from-parts (kind label parts make-instance)
  "The object a node of the in-memory front end stands for, given its KIND,
its LABEL and PARTS, the objects its children stand for, as a list.  See
OBJECT-FROM-NODE."
  (case kind
    (:list (copy-list parts))
    (:dotted-list (let ((result (first (last parts))))
                    (dolist (part (rest (reverse parts)) result)
                      (push part result))))
    (:vector (make-array (length parts) :initial-contents parts))
    (:string (copy-seq label))
    ((:symbol :number :character :object) label)
    (:instance (if make-instance
                   (funcall make-instance label parts)
                   (error 'structural-diff-type-error :datum kind
                                                      :expected-type '(not (eql :instance)))))
    (t (error 'structural-diff-type-error
              :datum kind
              :expected-type '(member :list :dotted-list :vector :string :symbol :number
                                      :character :object :instance)))))

(defun object-from-node (node &key make-instance)
  "The Lisp object the tree whose root is NODE stands for, made new: what
NODE-FROM-OBJECT makes a node from, given that node back.  A list, a
dotted list, a vector (a simple vector) and a string are new; a symbol, a
number, a character and an object of kind :object are the label itself.

An instance can't be made from its parts by this front end, which doesn't
know how.  MAKE-INSTANCE, when given, is a function of the name of the
class and the list of the objects the parts stand for, and makes it.
Without it, a node of kind :instance signals an error of type
STRUCTURAL-DIFF-TYPE-ERROR, and so does a node of a kind this front end
does not make."
  (labels ((walk (node)
             (object-from-parts (node-kind node) (node-label node)
                                (map 'list #'walk (node-children node))
                                make-instance)))
    (walk node)))

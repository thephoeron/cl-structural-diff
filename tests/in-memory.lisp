;;;; tests/in-memory.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The in-memory front end: the trees NODE-FROM-OBJECT makes of Lisp
;;;; objects.  The trials at the end hold the library against the
;;;; generators, which have their own account of the size of a tree and of
;;;; when two trees are the same.

(in-package #:cl-structural-diff/tests)

(define-group in-memory
  ;; What each object becomes.
  (check "each sort of object gives its kind of node"
         (equal (kinds-of (mapcar #'node-from-object
                                  (list '() '(1 2) '(1 . 2) '(1 2 . 3) "text" (vector 1 2)
                                        (make-array 0) 'symbol :keyword t 42 1/2 1.5f0 #c(1 2)
                                        #\a (make-instance 'probe-point :x 1 :y 2)
                                        (make-instance 'probe-closed) (make-array '(1 1))
                                        #'car)))
                '(:list :list :dotted-list :dotted-list :string :vector
                  :vector :symbol :symbol :symbol :number :number :number :number
                  :character :instance
                  :object :object
                  :object)))
  (check "NIL is a list with no children and no label"
         (let ((node (node-from-object nil)))
           (equal (list (node-kind node) (node-label node) (length (node-children node))
                        (node-size node))
                  '(:list nil 0 1))))
  (check "the children of a proper list are its elements, in order"
         (let ((node (node-from-object '(a "b" 3 (4)))))
           (equal (list (kinds-of (node-children node))
                        (labels-of (node-children node))
                        (node-label node)
                        (node-size node))
                  '((:symbol :string :number :list) (a "b" 3 nil) nil 6))))
  (check "the children of a dotted list are its elements and then its tail"
         (let ((pair (node-from-object '(a . b)))
               (longer (node-from-object '(1 2 . "end"))))
           (equal (list (node-kind pair) (labels-of (node-children pair))
                        (node-kind longer) (labels-of (node-children longer))
                        (kinds-of (node-children longer)))
                  '(:dotted-list (a b) :dotted-list (1 2 "end") (:number :number :string)))))
  (check "the children of a vector are its elements, up to its fill pointer"
         (equal (list (labels-of (node-children (node-from-object (vector 1 'b #\c))))
                      (labels-of (node-children
                                  (node-from-object (make-array 4 :initial-contents '(1 2 3 4)
                                                                  :fill-pointer 2))))
                      (length (node-children (node-from-object (vector))))
                      (labels-of (node-children (node-from-object (make-array 3 :element-type 'bit
                                                                                 :initial-contents '(1 0 1)))))
                      (kinds-of (node-children (node-from-object (vector (vector) "s" '())))))
                '((1 b #\c) (1 2) 0 (1 0 1) (:vector :string :list))))
  (check "a vector and a list of the same elements are different trees"
         (equal (list (node-equal (node-from-object (vector 1 2)) (node-from-object (list 1 2)))
                      (node-equal (node-from-object (vector 1 2))
                                  (node-from-object (make-array 2 :initial-contents '(1 2)
                                                                  :adjustable t))))
                '(nil t)))
  (check "a string is a leaf whose label is a copy of it"
         (let* ((text (copy-seq "abc"))
                (node (node-from-object text))
                (filled (node-from-object (make-array 5 :element-type 'character
                                                        :initial-contents "abcde"
                                                        :fill-pointer 3))))
           (setf (char text 0) #\z)
           (equal (list (node-label node)
                        (eq (node-label node) text)
                        (length (node-children node))
                        (node-label filled)
                        (node-equal node filled)
                        (node-label-test node))
                  '("abc" nil 0 "abc" t nil))))
  (check "symbols, numbers and characters are leaves labelled with themselves"
         (let ((nodes (mapcar #'node-from-object (list 'car :key t 7 -1/2 2.5d0 #\Space))))
           (equal (list (labels-of nodes)
                        (mapcar #'node-size nodes)
                        (mapcar #'node-label-test nodes))
                  (list (list 'car :key t 7 -1/2 2.5d0 #\Space)
                        '(1 1 1 1 1 1 1)
                        '(nil nil nil nil nil nil nil)))))
  (check "objects that are the same give trees that are node-equal and have one hash"
         (let ((one (node-from-object (list 'defun 'f (list 'x) "doc" (vector 1 2.5f0) (cons 'a 'b))))
               (other (node-from-object (list 'defun 'f (list 'x) (copy-seq "doc")
                                              (vector 1 2.5f0) (cons 'a 'b)))))
           (equal (list (node-equal one other)
                        (= (node-hash one) (node-hash other))
                        (node-size one))
                  '(t t 12))))
  (check "objects that differ in one place give trees that are not node-equal"
         (let ((base (node-from-object '(a (b "c") #(1 2) (d . e)))))
           (equal (mapcar (lambda (object) (node-equal base (node-from-object object)))
                          '((a (b "c") #(1 2) (d . e))
                            (x (b "c") #(1 2) (d . e))
                            (a (b "x") #(1 2) (d . e))
                            (a (b "c") #(1 3) (d . e))
                            (a (b "c") #(1 2) (d . x))
                            (a (b "c") #(1 2) (d e))
                            (a (b "c") (1 2) (d . e))
                            (a (b "c") #(1 2))
                            (a (b "c") #(1 2) (d . e) nil)
                            ((a) (b "c") #(1 2) (d . e))))
                  '(t nil nil nil nil nil nil nil nil nil))))
  (check "the hash tells apart objects that look alike"
         (all-different-p
          (hashes-of (list '() (vector) "" '(()) (vector '()) '(a b) '(a . b) (vector 'a 'b) "ab" 'ab
                           '("ab") '(a (b)) '((a) b) '((a b)) 1 "1" #\1 '|1| '(1) 1.0f0 1.0d0))))
  ;; These answers were worked out by this library on SBCL.  They are here
  ;; so that every implementation is held to the same ones.
  (check "node-from-object: the same hashes on every implementation"
         (equal (hashes-of (list '()
                                 '(defun twice (n) "Twice N." (+ n n 0))
                                 '(1 2 . 3)
                                 (vector 1/2 #\a "b" :c 'cons)
                                 '((1.5f0 -2.5d0) #(#c(0 1)) "tail" . end)))
                '(#x97A4718534AD3AE3 #x0CA965C4D630B7E2 #xF9234267A79CCDB8 #xF94E4FABEE3C0909
                  #x73CE8FB649CF11CC)))
  ;; Other objects.
  (check "an object of no known sort is a leaf compared with EQL unless a test is given"
         (let ((one (make-array '(2 2) :initial-element 0))
               (other (make-array '(2 2) :initial-element 0))
               (third (make-array '(2 2) :initial-element 1)))
           (equal (list (node-label (node-from-object one))
                        (length (node-children (node-from-object one)))
                        (eq (node-label-test (node-from-object one)) #'eql)
                        (node-equal (node-from-object one) (node-from-object one))
                        (node-equal (node-from-object one) (node-from-object other))
                        (node-equal (node-from-object one :test #'equalp)
                                    (node-from-object other :test #'equalp))
                        (node-equal (node-from-object one :test #'equalp)
                                    (node-from-object third :test #'equalp))
                        (node-equal (node-from-object (list 1 one) :test #'equalp)
                                    (node-from-object (list 1 other) :test #'equalp))
                        (= (node-hash (node-from-object one)) (node-hash (node-from-object third))))
                  (list one 0 t t nil t nil t t))))
  (check "the test is for objects of no known sort only"
         (equal (list (node-equal (node-from-object "abc" :test (constantly t))
                                  (node-from-object "abd" :test (constantly t)))
                      (node-equal (node-from-object '(1 a) :test (constantly t))
                                  (node-from-object '(2 a) :test (constantly t)))
                      (node-equal (node-from-object (list (make-instance 'probe-closed)) :test (constantly t))
                                  (node-from-object (list (make-instance 'probe-closed)) :test (constantly t))))
                '(nil nil t)))
  (check "object-parts opens up a class: an instance becomes a node of its parts"
         (let ((node (node-from-object (make-instance 'probe-point :x 1 :y '(2 3)))))
           (equal (list (node-kind node) (node-label node) (node-label-test node)
                        (kinds-of (node-children node)) (node-size node))
                  '(:instance probe-point nil (:number :list) 5))))
  (check "opened objects are the same when their classes and their parts are"
         (flet ((point (x y)
                  (node-from-object (make-instance 'probe-point :x x :y y)))
                (bag (&rest items)
                  (node-from-object (make-instance 'probe-bag :items (coerce items 'vector)))))
           (equal (list (node-equal (point 1 2) (point 1 2))
                        (node-equal (point 1 2) (point 1 3))
                        (node-equal (point 1 2) (bag 1 2))
                        (node-equal (bag 1 2) (bag 1 2))
                        (node-equal (bag) (bag))
                        (node-kind (bag))
                        (length (node-children (bag)))
                        (labels-of (node-children (bag 'a "b"))))
                  '(t nil nil t t :instance 0 (a "b")))))
  (check "an object is a leaf unless a method of object-parts opens it"
         (let ((closed (make-instance 'probe-closed)))
           (equal (list (multiple-value-list (object-parts closed))
                        (multiple-value-list (object-parts (make-instance 'probe-point :x 1 :y 2)))
                        (node-kind (node-from-object closed))
                        (eq (node-label (node-from-object closed)) closed))
                  '((() nil) ((1 2) t) :object t))))
  ;; Circular and shared structure.
  (check "a circular structure is refused, whichever way it comes back to itself"
         (let ((own-tail (list 1 2 3))
               (own-element (list 1 2 3))
               (own-vector (vector 1 2 3))
               (through-vector (list 1 (vector 2 nil)))
               (through-tail (list 1 2))
               (deep (list 1 (list 2 (list 3 nil))))
               (bag (make-instance 'probe-bag :items (vector 1 nil)))
               (point (make-instance 'probe-point :x 1 :y nil))
               (middle-tail (list 1 2 3 4 5))
               (long-ring (loop for index below 100 collect index))
               (own-cons (list 1 2 nil)))
           ;; The tail of MIDDLE-TAIL comes back to its third cons, and the
           ;; tail of LONG-RING to its thirty-eighth.  The last element of
           ;; OWN-CONS is the second cons of OWN-CONS itself.
           (setf (cdr (last middle-tail)) (cddr middle-tail))
           (setf (cdr (last long-ring)) (nthcdr 37 long-ring))
           (setf (third own-cons) (cdr own-cons))
           (setf (cdr (last own-tail)) own-tail)
           (setf (second own-element) own-element)
           (setf (aref own-vector 2) own-vector)
           (setf (aref (second through-vector) 1) through-vector)
           (setf (cdr (last through-tail)) (vector through-tail))
           (setf (second (second (second deep))) (cdr deep))
           (setf (aref (probe-items bag) 1) (list bag))
           ;; The parts of a point are a new list each time they are asked
           ;; for, so only the point itself can show that it came round.
           (setf (slot-value point 'y) (list point))
           (equal (mapcar #'circular-p
                          (list own-tail own-element own-vector through-vector through-tail
                                deep bag point (list 0 own-tail)
                                middle-tail long-ring own-cons '(1 2 3)))
                  '(t t t t t t t t t t t t nil))))
  (check "the error for a circular structure is the library's and carries the object"
         (let ((ring (list 1 2))
               (middle-tail (list 1 2 3 4 5))
               (long-ring (loop for index below 100 collect index))
               (own-cons (list 1 2 nil)))
           (setf (cdr (last ring)) ring)
           (setf (cdr (last middle-tail)) (cddr middle-tail))
           (setf (cdr (last long-ring)) (nthcdr 37 long-ring))
           (setf (third own-cons) (cdr own-cons))
           (flet ((refused-at (object)
                    ;; The object the error for OBJECT carries.
                    (handler-case (node-from-object object)
                      (circular-structure-error (condition)
                        (circular-structure-error-object condition)))))
             ;; A list whose tail comes round is refused at the first cons
             ;; the tail comes back to, wherever that cons is.
             (equal (list (signals-p 'structural-diff-error (lambda () (node-from-object ring)))
                          (eq (refused-at (list 0 ring)) ring)
                          (eq (refused-at middle-tail) (cddr middle-tail))
                          (eq (refused-at long-ring) (nthcdr 37 long-ring))
                          (eq (refused-at own-cons) (cdr own-cons)))
                    '(t t t t t)))))
  (check "shared structure is not circular: a shared part is in the tree each time"
         (let* ((part (list 1 2))
                (twice (list part part))
                (tail-shared (list (cons 0 part) 9))
                (later-cons (list 'a 'b 'c))
                (own-rest (list nil 'a 'b))
                (bag (make-instance 'probe-bag :items (vector part part)))
                (shared-vector (vector 1))
                (shared-point (make-instance 'probe-point :x 1 :y 2)))
           ;; The first element of LATER-CONS becomes a list that ends in
           ;; the last cons of LATER-CONS itself.
           (setf (first later-cons) (cons 'x (cddr later-cons)))
           ;; The first element of OWN-REST is the rest of OWN-REST.
           (setf (first own-rest) (rest own-rest))
           (setf (second tail-shared) part)
           (equal (list (node-size (node-from-object twice))
                        (node-size (node-from-object tail-shared))
                        (node-size (node-from-object later-cons))
                        (node-size (node-from-object (vector part twice part)))
                        (node-size (node-from-object bag))
                        (node-size (node-from-object (list shared-vector shared-vector)))
                        (node-size (node-from-object (list shared-point shared-point)))
                        (node-equal (node-from-object later-cons)
                                    (node-from-object '((x c) b c)))
                        (node-equal (node-from-object own-rest)
                                    (node-from-object '((a b) a b))))
                  '(7 8 6 14 7 5 7 t t))))
  (check "a list of a great many elements is made into a tree and compared"
         (let ((one (node-from-object (make-list 100000 :initial-element 7)))
               (other (node-from-object (make-list 100000 :initial-element 7)))
               (third (node-from-object (append (make-list 99999 :initial-element 7) (list 8)))))
           (equal (list (node-size one) (node-equal one other) (node-equal one third))
                  '(100001 t nil))))
  ;; Against the generators.
  (check-trials "trials: the size of a tree is the size the generators count"
      (rng size :count 200 :max-size 40)
    (let ((tree (random-tree rng size)))
      (= (node-size (node-from-object tree)) (tree-size tree))))
  (check-trials "trials: a tree made twice from one seed is node-equal with one hash"
      (rng size :count 200 :max-size 40)
    (let* ((seed (rng-next rng))
           (one (node-from-object (random-tree (make-rng seed) size)))
           (other (node-from-object (random-tree (make-rng seed) size))))
      (equal (list (node-equal one other) (= (node-hash one) (node-hash other)))
             '(t t))))
  ;; An edited tree is sometimes the same as it was and mostly is not.  In
  ;; these trials no two different trees have the same hash, which the
  ;; hash does not promise in general.
  (check-trials "trials: node-equal and the hash agree with the generators on edited trees"
      (rng size :count 300 :max-size 30)
    (let* ((tree (random-tree rng size))
           (edited (random-edits rng tree (rng-below rng 3) 4))
           (same (same-tree-p tree edited))
           (one (node-from-object tree))
           (other (node-from-object edited)))
      (equal (list (node-equal one other) (node-equal other one) (= (node-hash one) (node-hash other)))
             (list same same same)))))

;;; Back from trees to objects.

(define-group objects-from-trees
  (check "object-from-node gives back each sort of object"
         (equal (mapcar (lambda (object) (object-from-node (node-from-object object)))
                        (list '() '(1 2) '(1 . 2) '(1 2 . 3) "text" 'symbol :keyword 42 1/2 #\a))
                (list '() '(1 2) '(1 . 2) '(1 2 . 3) "text" 'symbol :keyword 42 1/2 #\a)))
  (check "a vector comes back as a simple vector of its elements"
         (let ((back (object-from-node (node-from-object (make-array 3 :initial-contents '(1 (2) "x")
                                                                       :adjustable t)))))
           (equal (list (simple-vector-p back) (equalp back #(1 (2) "x"))) '(t t))))
  (check "the object is made new, and a string is a copy"
         (let* ((string "abc")
                (list (list string (list 1)))
                (back (object-from-node (node-from-object list))))
           (equal (list (equal back list) (eq back list) (eq (second back) (second list))
                       (eq (first back) string)
                       (let ((node (node-from-object "abc")))
                         (eq (object-from-node node) (node-label node))))
                 '(t nil nil nil nil))))
  (check "a leaf of kind :object comes back as the object itself"
         (let ((object (make-instance 'probe-closed)))
           (eq (object-from-node (node-from-object object)) object)))
  (check "an instance is made by the function given, from its class name and parts"
         (let ((back (object-from-node (node-from-object (list (make-instance 'probe-point :x 1 :y '(2))))
                                       :make-instance (lambda (name parts)
                                                        (list :made name parts)))))
           (equal back '((:made probe-point (1 (2)))))))
  (check "an instance with no function to make it is a type error"
         (equal (list (signals-p 'structural-diff-type-error
                                 (lambda ()
                                   (object-from-node
                                    (node-from-object (make-instance 'probe-point :x 1 :y 2)))))
                      (handler-case (object-from-node
                                     (node-from-object (make-instance 'probe-point :x 1 :y 2)))
                        (type-error (condition) (type-error-datum condition))))
                '(t :instance)))
  (check "a node of a kind the front end does not make is a type error"
         (equal (handler-case (object-from-node (make-node :paragraph :children (list (make-node :symbol :label 'a))))
                  (structural-diff-type-error (condition) (type-error-datum condition)))
                :paragraph))
  (check-trials "trials: object-from-node undoes node-from-object"
      (rng size :count 200 :max-size 40)
    (let ((tree (random-tree rng size)))
      (same-tree-p (object-from-node (node-from-object tree)) tree))))

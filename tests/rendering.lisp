;;;; tests/rendering.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of the marker tree that RENDER-MARKERS makes.

(in-package #:cl-structural-diff/tests)

(define-group rendering
  (check "an insert, a delete and a replace are marked where they happen"
         (equal (list (rendered '(a b c) (hand-script '(:insert () (:at () 3) d)))
                      (rendered '(a b c) (hand-script '(:delete (1) nil nil)))
                      (rendered '(a b c) (hand-script '(:replace (1) nil x))))
                '("(A B C {+ D})" "(A {- B} C)" "(A {B => X} C)")))
  (check "a replace of the root is a marker in place of the tree"
         (equal (rendered "abc" (diff (tree "abc") (tree "abd")))
                "{\"abc\" => \"abd\"}"))
  (check "a move is marked where it leaves and where it lands, numbered in script order"
         (equal (rendered '(a b c) (hand-script '(:move (2) (:at () 0) nil)
                                                '(:move (1) (:at () 0) nil)))
                "({>1 C} {>2 B} A {<2 B} {<1 C})"))
  (check "a moved node shows its own changes where it lands and as it was where it leaves"
         (equal (rendered '(a (b)) (hand-script '(:move (1) (:at () 0) nil)
                                                '(:replace (1 0) nil z)))
                "({>1 ({B => Z})} A {<1 (B)})"))
  (check "a move out of a node that is deleted is marked inside the deleted node"
         (equal (rendered '(a (b c)) (hand-script '(:delete (1) nil nil)
                                                  '(:move (1 0) (:at () 2) nil)))
                "(A {- ({<1 B} C)} {>1 B})"))
  (check "a wrap shows what it takes in, and an unwrap what it lets go, with no moves"
         (equal (list (rendered '(a b c d) (diff (tree '(a b c d)) (tree '(a (b c) d))))
                      (rendered '(a (b c) d) (diff (tree '(a (b c) d)) (tree '(a b c d)))))
                '("(A {wrap (B C)} D)" "(A {unwrap (B C)} D)")))
  (check "a move into an insert is marked inside the insert"
         (equal (rendered '(k (f a b) z) (diff (tree '(k (f a b) z)) (tree '(k (g (f a c)) z))))
                "(K {+ (G {>1 (F A {B => C})})} {<1 (F A B)} Z)"))
  (check "vectors and dotted lists keep their shape"
         (equal (list (rendered '(a #(1 2)) (diff (tree '(a #(1 2))) (tree '(a #(1 3)))))
                      (rendered '(a . b) (diff (tree '(a . b)) (tree '(a . c)))))
                '("(A #(1 {2 => 3}))" "(A . {B => C})")))
  (check "an instance is shown as a marker with its class and its parts"
         (let ((point (make-instance 'probe-point :x 1 :y 2)))
           (equal (rendered (list point) (diff (tree (list point)) (tree (list point 3))))
                  "({instance PROBE-POINT 1 2} {+ 3})")))
  (check "a marker has a kind, a number and parts"
         (let* ((tree (marker-tree (tree '(a b)) (hand-script '(:move (1) (:at () 0) nil))))
                (markers (remove-if-not (lambda (part) (typep part 'marker)) tree)))
           (equal (mapcar (lambda (marker)
                            (list (marker-kind marker) (marker-number marker) (marker-parts marker)))
                          markers)
                  '((:move-to 1 (b)) (:move-from 1 (b))))))
  (check "no edits give the base back as an object, and a list of edits will do"
         (equal (list (render-markers (tree '(a (b))) '())
                      (rendered '(a b) (script-edits (hand-script '(:delete (0) nil nil)))))
                '((:diff :definition nil :level 1 :tree (a (b))) "({- A} B)")))
  (check "printed readably, a marker is a structure that reads back"
         (let* ((marker (marker-tree (tree "a") (hand-script '(:replace () nil "b"))))
                (printed (with-standard-io-syntax (prin1-to-string marker)))
                (back (with-standard-io-syntax (read-from-string printed))))
           (equal (list (search "#S(" printed)
                        (marker-kind back) (marker-number back) (marker-parts back))
                  '(0 :replace nil ("a" "b")))))
  (check "edits that don't fit, and what is not a node or a script, are errors"
         (equal (list (edit-error-reason-of
                       (lambda () (render-markers (tree '(a)) (hand-script '(:delete (3) nil nil)))))
                      (type-error-datum-of (lambda () (render-markers '(a) '())))
                      (type-error-datum-of (lambda () (render-markers (tree '(a)) :script))))
                '(:no-such-node (a) :script)))
  (check "a node of a kind the front end does not make is a type error"
         (eq (type-error-datum-of
              (lambda () (render-markers (make-node :paragraph :children (list (make-node :symbol :label 'a)))
                                         '())))
             :paragraph))
  (check-trials "trials: every diff of random trees renders"
      (rng size :count 200 :max-size 30)
    (let* ((tree (random-tree rng size))
           (edited (random-edits rng tree (rng-below rng 4) 4)))
      (render-markers (tree tree) (diff (tree tree) (tree edited)))
      t)))

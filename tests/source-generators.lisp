;;;; tests/source-generators.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The generator of source text (tests/generators/source.lisp).  The
;;;; trials of the source front end lean on it, so it is tested here on its
;;;; own, against answers worked out by hand.

(in-package #:cl-structural-diff/tests)

(defun descriptions-from-seeds (count size &rest keys)
  "The descriptions RANDOM-SOURCE makes from the seeds 0 up to COUNT."
  (loop for seed below count
        collect (apply #'random-source (make-rng seed) size keys)))

(defun description-nodes (description)
  "DESCRIPTION and every description under it, in the order a reader meets
them."
  (cons description (loop for child in (third description)
                          append (description-nodes child))))

(defun description-pieces (description)
  "Every piece of trivia in DESCRIPTION and under it."
  (loop for node in (description-nodes description)
        append (append (fourth node) (fifth node) (sixth node))))

(define-group source-generators
  (check "source-text prints a description and gives every node's range"
         (multiple-value-bind (text ranges)
             (source-text (list :source nil
                                (list (list :list nil
                                            (list (list :symbol "a" '() nil nil nil)
                                                  (list :quote "'" (list (list :number "1" '() nil nil nil))
                                                        '((:whitespace " ")) nil nil))
                                            nil nil '((:whitespace " ")))
                                      (list :dotted-list nil
                                            (list (list :symbol "b" '() nil nil nil)
                                                  (list :string "\"c\"" '() '((:whitespace " ")) nil nil))
                                            (list (list :whitespace (string #\Newline))
                                                  '(:comment "; x")
                                                  (list :whitespace (string #\Newline)))
                                            '((:whitespace " ")) nil)
                                      (list :vector "#(" '() nil nil nil))
                                nil nil '((:comment "; end"))))
           (all-true (string= text (format nil "(a '1 )~%; x~%(b . \"c\")#(); end"))
                (equal ranges '((0 29) (0 7) (1 2) (3 5) (4 5) (12 21) (13 14) (17 20) (21 24))))))
  (check "source-text counts code points, so a surrogate pair is one"
         (equal (nth-value 1 (source-text (list :source nil
                                                (list (list :symbol (string-of-code-points #x1D465 #x41)
                                                            '() nil nil nil))
                                                nil nil '((:whitespace " ")))))
                '((0 3) (0 2))))
  (check "source-text counts a surrogate pair held as two characters as one code point"
         (let ((label (string-of-codes #xD835 #xDC65)))
           (or (null label)
               (equal (nth-value 1 (source-text (list :source nil (list (list :symbol label '() nil nil nil))
                                                      nil nil nil)))
                      '((0 1) (0 1))))))
  (check "one seed gives one description"
         (equal (descriptions-from-seeds 20 30) (descriptions-from-seeds 20 30)))
  (check "a description's root is of kind :source, with nothing before it"
         (every (lambda (size)
                  (every (lambda (description)
                           (all-true (eq (first description) :source)
                                (eq nil (second description))
                                (eq nil (fourth description))
                                (eq nil (fifth description))))
                         (descriptions-from-seeds 50 size)))
                '(0 1 5 30)))
  (check-none "every kind of node is drawn"
              (set-difference '(:source :list :dotted-list :vector :symbol :number :string
                                :character :bit-vector :label-reference :opaque :quote
                                :quasiquote :unquote :unquote-splicing :function :read-eval
                                :reader-conditional :array :complex :structure :pathname
                                :label-definition)
                              (mapcar #'first (mapcan #'description-nodes
                                                      (descriptions-from-seeds 400 30)))))
  (check-none "every kind of trivia is drawn"
              (set-difference '(:whitespace :comment :block-comment :byte-order-mark)
                              (mapcar #'first (mapcan #'description-pieces
                                                      (descriptions-from-seeds 400 30)))))
  (check-none "standard text has only the kinds CL:READ reads plainly, and white space"
              (remove-duplicates
               (set-difference (append (mapcar #'first (mapcan #'description-nodes
                                                               (descriptions-from-seeds 400 30 :standard t)))
                                       (mapcar #'first (mapcan #'description-pieces
                                                               (descriptions-from-seeds 400 30 :standard t))))
                               '(:source :list :vector :symbol :number :string :quote :function
                                 :whitespace))))
  (check "standard text draws every one of its kinds"
         (eq nil (set-difference '(:list :vector :symbol :number :string :quote :function)
                               (mapcar #'first (mapcan #'description-nodes
                                                       (descriptions-from-seeds 400 30 :standard t)))))))

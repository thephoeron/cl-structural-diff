;;;; tests/tools/ted-ratio.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; How close the scripts DIFF makes come to the exact tree edit distance:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/ted-ratio.lisp
;;;;
;;;; For seeded random pairs of small trees, it divides the cost of the
;;;; script by the tree edit distance of Zhang and Shasha, and prints the
;;;; least, the mean and the greatest ratio, with how many pairs come out
;;;; below 1, at 1 and above 1.  The cost is SCRIPT-COST of the tests: an
;;;; insert costs the nodes it brings in, a replace the nodes of the old
;;;; subtree and of the new one less one, a delete the nodes it takes away
;;;; that no move carries out, and a move 1.  The tree edit distance has
;;;; no moves, so a script with a move can cost less than it, and a ratio
;;;; under 1 is no error.  The numbers are a measure, not a promise; the
;;;; promise the tests check is that the script with its moves counted as
;;;; deletes and inserts costs no less than the distance.
;;;;
;;;; Pairs whose distance is 0 are equal trees, whose script is empty; they
;;;; are counted apart.  The run is the same every time.  It uses only
;;;; seeded random numbers and exact rationals, so it should give the same
;;;; figures on any Lisp, but it has only been run on SBCL.

(unless (find-package "ASDF")
  (handler-case (require "asdf")
    (error () (require "ASDF"))))

(push (make-pathname :name nil :type nil :version nil
                     :directory (butlast (pathname-directory *load-truename*) 2)
                     :defaults *load-truename*)
      asdf:*central-registry*)

(asdf:load-system "cl-structural-diff/tests")

(in-package #:cl-structural-diff/tests)

(defun ted-ratios (count size keys)
  "Two values: the ratios of script cost to tree edit distance of COUNT
random pairs of trees of SIZE nodes or fewer, diffed with the keyword
arguments KEYS, and the number of pairs whose distance is 0."
  (let ((rng (make-rng 1))
        (ratios '())
        (equal-pairs 0))
    (dotimes (i count)
      (multiple-value-bind (tree edited) (random-pair rng size)
        (let* ((base (tree tree))
               (target (tree edited))
               (distance (tree-edit-distance base target))
               (cost (script-cost base (apply #'diff base target keys))))
          (if (zerop distance)
              (incf equal-pairs)
              (push (/ cost distance) ratios)))))
    (values (nreverse ratios) equal-pairs)))

(defun print-ratios (title count size keys)
  "Print one line of figures for COUNT pairs of SIZE nodes or fewer, diffed
with KEYS."
  (multiple-value-bind (ratios equal-pairs) (ted-ratios count size keys)
    (format t "~&~A~%  ~D pairs, ~D of them equal trees; over the other ~D:~%"
            title count equal-pairs (length ratios))
    (format t "  least ~,3F, mean ~,3F, greatest ~,3F~%"
            (reduce #'min ratios) (/ (reduce #'+ ratios) (length ratios)) (reduce #'max ratios))
    (format t "  below 1: ~D, at 1: ~D, above 1: ~D~%"
            (count-if (lambda (r) (< r 1)) ratios)
            (count-if (lambda (r) (= r 1)) ratios)
            (count-if (lambda (r) (> r 1)) ratios))))

(print-ratios "The defaults (budget 64, min-size 2):" 1000 20 '())
(print-ratios "Every gap over the budget (budget 0):" 1000 20 '(:budget 0))

;;;; The base of the merge that CI runs through the launcher on each Lisp.

<<<<<<< ours
(defparameter *limit* 20)
=======
(defparameter *limit* 30)
>>>>>>> theirs

(defun area (shape)
  (* (width shape) (depth shape)))

(defun greet (who) (format nil "Hi, ~A!" who))

(defun λ-id (y) y)

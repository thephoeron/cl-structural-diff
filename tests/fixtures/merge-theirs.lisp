;;;; The base of the merge that CI runs through the launcher on each Lisp.

(defun area (shape)
  (* (width shape) (depth shape)))

(defun greet (name) (format nil "Hi, ~A!" name))

(defun λ-id (y) y)

(defparameter *limit* 30)

;;;; The base of the merge that CI runs through the launcher on each Lisp.

(defun area (shape)
  (* (width shape) (height shape)))

(defun greet (name) (format nil "Hello, ~A" name))

(defun λ-id (x) x)

(defparameter *limit* 10)

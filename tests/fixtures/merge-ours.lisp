;;;; The base of the merge that CI runs through the launcher on each Lisp.

(defparameter *limit* 20)

(defun area (shape)
  (* (width shape) (height shape)))

(defun greet (who) (format nil "Hello, ~A" who))

(defun λ-id (x) x)

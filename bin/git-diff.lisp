;;;; bin/git-diff.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; What bin/cl-structural-diff-git runs in the Lisp it starts.  It loads
;;;; cl-structural-diff from the checkout CL_STRUCTURAL_DIFF_HOME names,
;;;; calls GIT-DIFF with the words in CL_STRUCTURAL_DIFF_ARG_1 and on
;;;; (CL_STRUCTURAL_DIFF_ARGC of them), or GIT-MERGE with the words after
;;;; the first when the first is --merge, and writes what it printed, in
;;;; UTF-8, to the files CL_STRUCTURAL_DIFF_OUTPUT and
;;;; CL_STRUCTURAL_DIFF_ERRORS, and then its exit status to the file
;;;; CL_STRUCTURAL_DIFF_STATUS.  The launcher takes the status file as the
;;;; sign that the function returned.
;;;;
;;;; Like the test runner, this script uses UIOP, which comes with ASDF,
;;;; for what standard Common Lisp has no way to do: read the environment,
;;;; read a file name as the system writes it, and quit.  The library
;;;; doesn't use it.

(unless (find-package "ASDF")
  (handler-case (require "asdf")
    (error () (require "ASDF"))))

(defpackage #:cl-structural-diff/git-command
  (:use #:cl))
(in-package #:cl-structural-diff/git-command)

(defun setting (name)
  (or (uiop:getenv name)
      (error "The launcher did not set ~A." name)))

(defun utf-8-octets (string)
  "The octets of STRING in UTF-8.  A pair of UTF-16 surrogates, which the
library makes of a code point past a Lisp's characters, is one code point."
  (let ((octets (make-array (length string) :element-type '(unsigned-byte 8)
                                            :adjustable t :fill-pointer 0))
        (index 0)
        (length (length string)))
    (loop while (< index length)
          do (let ((code (char-code (char string index))))
               (incf index)
               (when (and (<= #xD800 code #xDBFF) (< index length)
                          (<= #xDC00 (char-code (char string index)) #xDFFF))
                 (setf code (+ #x10000 (ash (- code #xD800) 10)
                               (- (char-code (char string index)) #xDC00)))
                 (incf index))
               (flet ((put (octet) (vector-push-extend octet octets)))
                 (cond ((< code #x80) (put code))
                       ((< code #x800)
                        (put (logior #xC0 (ash code -6)))
                        (put (logior #x80 (logand code #x3F))))
                       ((< code #x10000)
                        (put (logior #xE0 (ash code -12)))
                        (put (logior #x80 (logand (ash code -6) #x3F)))
                        (put (logior #x80 (logand code #x3F))))
                       (t
                        (put (logior #xF0 (ash code -18)))
                        (put (logior #x80 (logand (ash code -12) #x3F)))
                        (put (logior #x80 (logand (ash code -6) #x3F)))
                        (put (logior #x80 (logand code #x3F))))))))
    octets))

(defun write-file-octets (name string)
  (with-open-file (out (uiop:parse-native-namestring name)
                       :direction :output :element-type '(unsigned-byte 8)
                       :if-exists :supersede :if-does-not-exist :create)
    (write-sequence (utf-8-octets string) out)))

(defun main ()
  (push (uiop:ensure-directory-pathname
         (uiop:parse-native-namestring (setting "CL_STRUCTURAL_DIFF_HOME")))
        asdf:*central-registry*)
  (asdf:load-system "cl-structural-diff")
  (let* ((count (parse-integer (setting "CL_STRUCTURAL_DIFF_ARGC")))
         (words (loop for i from 1 to count
                      collect (setting (format nil "CL_STRUCTURAL_DIFF_ARG_~D" i))))
         (output (make-string-output-stream :element-type 'character))
         (errors (make-string-output-stream :element-type 'character))
         (merging (and words (string= (first words) "--merge")))
         (status (funcall (uiop:find-symbol* (if merging "GIT-MERGE" "GIT-DIFF")
                                             "CL-STRUCTURAL-DIFF/GIT")
                          (if merging (rest words) words)
                          :stream output :error-stream errors
                          :path-parser #'uiop:parse-native-namestring)))
    (write-file-octets (setting "CL_STRUCTURAL_DIFF_OUTPUT") (get-output-stream-string output))
    (write-file-octets (setting "CL_STRUCTURAL_DIFF_ERRORS") (get-output-stream-string errors))
    (write-file-octets (setting "CL_STRUCTURAL_DIFF_STATUS") (format nil "~D~%" status))))

;;; An error anywhere is shown in what the Lisp prints, which the launcher
;;; shows when no status was written.
(handler-case (main)
  (error (condition)
    (format *error-output* "~&~A~%" condition)
    (uiop:quit 3)))
(uiop:quit 0)

;;;; tests/strings.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; LispWorks starts with base characters, whose codes are below 256, as
;;;; the element type of the strings that WITH-OUTPUT-TO-STRING,
;;;; MAKE-STRING-OUTPUT-STREAM and MAKE-STRING build when they are given
;;;; none, and as the meaning of the type STRING given to COERCE,
;;;; CONCATENATE, MAP or MAKE-SEQUENCE (LispWorks User Guide and Reference
;;;; Manual 8.1, sections 26.3.5 and 26.6).  Such a string can't hold a
;;;; character such as a lambda.  The other Lisps the tests run on start
;;;; with every character, so no run there shows the fault, and these
;;;; checks read the source instead: every string the library and its
;;;; tests build names its element type.  Every file that is compiled is
;;;; ASCII as well, so that no Lisp's choice of encoding for a source file
;;;; matters.

(in-package #:cl-structural-diff/tests)

(defparameter *string-type-takers*
  '(("coerce" . 2) ("concatenate" . 1) ("map" . 1) ("make-sequence" . 1)
    ("merge" . 1))
  "The functions that take a type of sequence to build, each with the
place of that type in a call: 1 for the first argument.")

(defparameter *default-string-types*
  '("string" "simple-string" "base-string" "simple-base-string")
  "The names of the types of string that leave the element type to the
Lisp, or make it a base character.")

(defun token-name (node)
  "The name of the symbol NODE, in lower case and without its package, or
NIL when NODE is not a symbol."
  (and (eq (node-kind node) :symbol)
       (let ((label (node-label node)))
         (string-downcase (subseq label (1+ (or (position #\: label :from-end t) -1)))))))

(defun names-element-type-p (node)
  "True when the elements of the list NODE include the keyword
:ELEMENT-TYPE."
  (some (lambda (child)
          (and (eq (node-kind child) :symbol)
               (string-equal (node-label child) ":element-type")))
        (node-children node)))

(defun default-string-type-p (node)
  "True when NODE is a quoted name of a type in *DEFAULT-STRING-TYPES*."
  (and (eq (node-kind node) :quote)
       (member (token-name (aref (node-children node) 0)) *default-string-types*
               :test #'equal)
       t))

(defun called-function-name (node)
  "The name of the function that NODE names as #'NAME or 'NAME, as
TOKEN-NAME gives it, or NIL."
  (and (member (node-kind node) '(:function :quote))
       (token-name (aref (node-children node) 0))))

(defun default-string-builder-p (node)
  "True when NODE is a form that builds a string with the Lisp's default
element type, called directly or through APPLY or FUNCALL."
  (let* ((children (node-children node))
         (head (and (eq (node-kind node) :list)
                    (plusp (length children))
                    (token-name (aref children 0))))
         (through (and (member head '("apply" "funcall") :test #'equal)
                       (>= (length children) 2)))
         (name (if through (called-function-name (aref children 1)) head))
         (shift (if through 1 0)))
    (cond ((equal name "with-output-to-string")
           (not (and (> (length children) 1)
                     (eq (node-kind (aref children 1)) :list)
                     (names-element-type-p (aref children 1)))))
          ((member name '("make-string-output-stream" "make-string") :test #'equal)
           (not (names-element-type-p node)))
          (t (let ((place (let ((taken (cdr (assoc name *string-type-takers* :test #'equal))))
                            (and taken (+ taken shift)))))
               (and place
                    (> (length children) place)
                    (default-string-type-p (aref children place))))))))

(defun default-string-builders (text)
  "The lines of the source TEXT on which a form starts that builds a
string with the Lisp's default element type."
  (let ((lines '()))
    (labels ((walk (node)
               (when (default-string-builder-p node)
                 (push (third (node-source-range node)) lines))
               (map nil #'walk (node-children node))))
      (walk (read-source text)))
    (nreverse lines)))

(defun ascii-octets-p (octets)
  "True when every one of OCTETS is the code of an ASCII character."
  (every (lambda (octet) (< octet 128)) octets))

(defun compiled-sources ()
  "The files of Lisp source that are compiled or loaded to run the library
and its tests: the system definition, the files of src/ and tests/ with
the harness and the generators, the test runner, and what the git command
loads.  The other tools in tests/tools/ run on SBCL alone and are left
out."
  (append (directory (checkout-file "*.asd"))
          (loop for directory in '("src/" "tests/" "tests/harness/" "tests/generators/")
                append (directory (merge-pathnames "*.lisp" (checkout-file directory))))
          (list (checkout-file "tests/tools/run-tests.lisp")
                (checkout-file "bin/git-diff.lisp"))))

(define-group strings
  (check-none "every string the library and its tests build names its element type"
              (loop for file in (compiled-sources)
                    for lines = (default-string-builders (file-text file))
                    when lines
                      collect (list (enough-namestring file *checkout*) lines)))
  (check-none "every file compiled to run the library and its tests is ASCII"
              (loop for file in (compiled-sources)
                    unless (ascii-octets-p (file-octets file))
                      collect (enough-namestring file *checkout*)))
  (check "the search for strings of the default element type finds each kind and lets the others be"
         (equal (mapcar #'default-string-builders
                        '("(with-output-to-string (out) (f out))"
                          "(with-output-to-string (out nil :element-type 'character) (f out))"
                          "(with-output-to-string)"
                          "(with-output-to-string x)"
                          "(make-string-output-stream)"
                          "(cl:make-string-output-stream :element-type 'character)"
                          "(make-string 3 :initial-element #\\a)"
                          "(make-string 3 :element-type 'character)"
                          "(coerce x 'string)"
                          "(coerce x 'simple-string)"
                          "(COERCE x 'cl:string)"
                          "(coerce x '(vector character))"
                          "(coerce x string)"
                          "(coerce x)"
                          "(concatenate 'string a b)"
                          "(concatenate '(vector character) a b)"
                          "(map 'base-string #'f x)"
                          "(make-sequence 'simple-base-string 3)"
                          "(typep x 'string)"
                          "((f) 'string)"
                          "()"
                          "(f
  (g (with-output-to-string (s))))"))
                '((1) () (1) (1) (1) () (1) () (1) (1) (1) () () () (1) () (1) (1) () () () (2))))
  (check "the search finds strings built through apply or funcall, and by merge"
         (equal (mapcar #'default-string-builders
                        '("(apply #'concatenate 'string xs)"
                          "(apply #'concatenate '(vector character) xs)"
                          "(funcall 'coerce x 'simple-string)"
                          "(funcall #'coerce x '(vector character))"
                          "(funcall #'make-string-output-stream)"
                          "(apply f 'string xs)"
                          "(apply)"
                          "(merge 'string a b #'char<)"
                          "(apply #'merge 'base-string args)"))
                '((1) () (1) () (1) () () (1) (1))))
  (check "same-text-p reads CR LF and a CR alone as LF, and tells other text apart"
         (let ((cr (string-of-code-points 13))
               (lf (string-of-code-points 10)))
           (equal (list (same-text-p (lines "a" "b") (format nil "a~A~Ab~A~A" cr lf cr lf))
                        (same-text-p (format nil "a~Ab~A" cr cr) (lines "a" "b"))
                        (same-text-p (format nil "a~A~A~A" cr cr lf) (lines "a" ""))
                        (same-text-p (lines "a") (lines "b"))
                        (same-text-p (lines "a") (lines "a" ""))
                        (same-text-p "" ""))
                  '(t t t nil nil t))))
  (check "the check of a file's octets tells ASCII from other text"
         (equal (list (ascii-octets-p (utf-8-octets "(f x) ; a ~ b"))
                      (ascii-octets-p (utf-8-octets (string-of-code-points #x3BB)))
                      (ascii-octets-p (octets #x7F))
                      (ascii-octets-p (octets #x80)))
                '(t nil t nil))))

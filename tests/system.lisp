;;;; tests/system.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; What the system definition promises: no dependencies, a test system
;;;; that depends on the library alone, a version that follows Semantic
;;;; Versioning, and who wrote and who maintains it.

(in-package #:cl-structural-diff/tests)

(defun version-number-p (string)
  "True if STRING is a number as Semantic Versioning 2.0.0 writes one in a
version core: digits only, at least one, and no leading zero unless it is
0 itself."
  (and (plusp (length string))
       (every #'digit-char-p string)
       (or (= 1 (length string))
           (char/= #\0 (char string 0)))))

(defun split-at-dots (string)
  "The parts of STRING between its dots, as a list of strings."
  (loop for start = 0 then (1+ end)
        for end = (position #\. string :start start)
        collect (subseq string start end)
        while end))

(defun version-core-p (string)
  "True if STRING is a version core of Semantic Versioning 2.0.0: three
numbers with dots between them."
  (let ((parts (split-at-dots string)))
    (and (= 3 (length parts))
         (every #'version-number-p parts))))

#+asdf
(define-group system
  (check "the check of a version tells good ones from bad ones"
         (equal (mapcar #'version-core-p
                        '("0.0.1" "10.20.30" "0.0.0" "1.2" "1.2.3.4" "1.x.3" "01.2.3" "1..3" ""))
                '(t t t nil nil nil nil nil nil)))
  (check "the library's version follows Semantic Versioning"
         (version-core-p (asdf:component-version (asdf:find-system "cl-structural-diff"))))
  (check "the test system has the library's version"
         (equal (asdf:component-version (asdf:find-system "cl-structural-diff/tests"))
                (asdf:component-version (asdf:find-system "cl-structural-diff"))))
  (check "the library depends on nothing"
         (equal (list (asdf:system-depends-on (asdf:find-system "cl-structural-diff"))
                      (asdf:system-defsystem-depends-on (asdf:find-system "cl-structural-diff")))
                '(() ())))
  (check "the test system depends on the library and on nothing else"
         (equal (list (asdf:system-depends-on (asdf:find-system "cl-structural-diff/tests"))
                      (asdf:system-defsystem-depends-on
                       (asdf:find-system "cl-structural-diff/tests")))
                '(("cl-structural-diff") ())))
  (check "the system names its author, its maintainer and its licence"
         (equal (list (asdf:system-author (asdf:find-system "cl-structural-diff"))
                      (asdf:system-maintainer (asdf:find-system "cl-structural-diff"))
                      (asdf:system-license (asdf:find-system "cl-structural-diff")))
                '("Claude (Anthropic)"
                  "\"the Phoeron\" Colin J.E. Lupton <thephoeron@protonmail.com>"
                  "MIT"))))

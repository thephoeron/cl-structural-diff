;;;; tests/tools/coverage.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Branch coverage of cl-structural-diff, of its test harness and of its
;;;; tests, measured on SBCL with sb-cover while the tests run:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/coverage.lisp
;;;;
;;;; It compiles both systems with coverage recording into coverage/fasl/,
;;;; so the usual compiled files are left alone, runs the tests, and writes
;;;; sb-cover's HTML report to coverage/.  Then it reads that report and
;;;; prints, for every source file, how many branches were taken out of how
;;;; many.  The run passes, with exit status 0, only when the tests pass
;;;; and every branch was taken both ways or is listed, with its reason, in
;;;; tests/tools/unreached-branches.lisp.  An entry of that list that
;;;; matches no branch fails the run too, so the list can't go stale.
;;;;
;;;; sb-cover is a contrib module of SBCL.  Only this script loads it: the
;;;; test system does not, and runs without it on the other Lisps.  The
;;;; counts come from sb-cover's report pages, whose layout may change with
;;;; SBCL; the script stops with an error when it can't read them.

(require "asdf")
(require "sb-cover")

(defpackage #:cl-structural-diff/coverage
  (:use #:cl))

(in-package #:cl-structural-diff/coverage)

(defparameter *root*
  (make-pathname :name nil :type nil :version nil
                 :directory (butlast (pathname-directory *load-truename*) 2)
                 :defaults *load-truename*)
  "The top of the checkout: two directories above this file.")

(defun under-root (relative)
  "The pathname RELATIVE, a string, under the top of the checkout."
  (merge-pathnames relative *root*))

;;; Reading files.

(defun file-string (pathname)
  "The whole text of the file PATHNAME."
  (with-open-file (in pathname)
    (let* ((text (make-string (file-length in)))
           (end (read-sequence text in)))
      (subseq text 0 end))))

(defun file-lines (pathname)
  "The lines of the file PATHNAME, as a list of strings."
  (with-open-file (in pathname)
    (loop for line = (read-line in nil)
          while line
          collect line)))

(defun pieces-after (marker text)
  "The pieces of TEXT that follow each place MARKER occurs, in order.  What
comes before the first MARKER is left out."
  (let ((pieces '())
        (start (search marker text)))
    (loop while start
          do (let ((next (search marker text :start2 (+ start (length marker)))))
               (push (subseq text (+ start (length marker)) next) pieces)
               (setf start next)))
    (reverse pieces)))

(defun between (before after text)
  "The part of TEXT between the first BEFORE and the next AFTER, or NIL."
  (let* ((start (search before text))
         (from (and start (+ start (length before))))
         (end (and from (search after text :start2 from))))
    (and end (subseq text from end))))

(defun texts-between-tags (text)
  "The texts between the HTML tags of TEXT that are not blank."
  (let ((texts '())
        (close (position #\> text)))
    (loop while close
          do (let* ((open (or (position #\< text :start close) (length text)))
                    (piece (string-trim " " (subseq text (1+ close) open))))
               (when (plusp (length piece))
                 (push piece texts))
               (setf close (position #\> text :start open))))
    (reverse texts)))

;;; Reading sb-cover's report.

(defun index-rows (index)
  "What the report's index INDEX, a string, says of each source file: a
list of the file's pathname, the name of its page, and the numbers of
expressions covered, expressions in all, branches covered and branches in
all."
  (let ((directory nil)
        (rows '()))
    (dolist (row (pieces-after "<tr" index))
      (let ((texts (texts-between-tags row))
            (page (between "href='" "'" row)))
        (cond ((search "class='subheading'" row)
               (setf directory (first texts)))
              (page
               (unless (and directory (= 7 (length texts)))
                 (error "Can't read this row of sb-cover's index: ~A" row))
               (push (list (merge-pathnames (first texts) (pathname directory))
                           page
                           (parse-integer (second texts))
                           (parse-integer (third texts))
                           (parse-integer (fifth texts))
                           (parse-integer (sixth texts)))
                     rows)))))
    (reverse rows)))

(defun partly-taken-lines (page)
  "The source lines on which the report page PAGE, a string, marks a branch
that was not taken both ways: a list of a line number and how the branch
was taken."
  (let ((lines '()))
    (dolist (piece (pieces-after "<div class='source'>" page))
      (let ((number (between "<div class='line-number'><code>" "</code>" piece))
            (how (cond ((search "class='state-10'" piece) "taken neither way")
                       ((or (search "class='state-6'" piece)
                            (search "class='state-9'" piece))
                        "taken one way only"))))
        (when how
          (push (list (parse-integer number) how) lines))))
    (reverse lines)))

(defun relative-name (pathname)
  "The name of the file PATHNAME from the top of the checkout, with slashes."
  (enough-namestring pathname *root*))

;;; The run.

(defun run-tests ()
  "Run the tests of the freshly compiled system.  True if they passed."
  (handler-case
      (funcall (intern "TEST-ALL" "CL-STRUCTURAL-DIFF/TESTS"))
    (error (condition)
      (format t "~&~A~%" condition)
      nil)))

(defun main ()
  "Measure, report, and return true if the run passes."
  (let* ((tests-passed (run-tests))
         (index (sb-cover:report (under-root "coverage/")))
         (rows (remove-if-not (lambda (row)
                                (eql 0 (search (namestring *root*) (namestring (first row)))))
                              (index-rows (file-string index))))
         (listed (with-open-file (in (under-root "tests/tools/unreached-branches.lisp"))
                   (read in)))
         (matched '())
         (unlisted 0)
         (branches 0)
         (branches-taken 0))
    (when (null rows)
      (error "sb-cover's index names no file of this checkout."))
    (format t "~&~%Branch coverage, from sb-cover's report in coverage/:~%")
    (dolist (row rows)
      (destructuring-bind (pathname page expressions-covered expressions taken total) row
        (let ((name (relative-name pathname)))
          (format t "  ~A: ~D of ~D branch~:*~[es~;~:;es~] taken, ~D of ~D expressions~%"
                  name taken total expressions-covered expressions)
          (incf branches total)
          (incf branches-taken taken)
          (let ((source (file-lines pathname)))
            (loop for (number how) in (partly-taken-lines (file-string (under-root (format nil "coverage/~A" page))))
                  do (let* ((text (string-trim " " (nth (1- number) source)))
                            (entry (find-if (lambda (entry)
                                              (and (string= name (first entry))
                                                   (string= text (second entry))))
                                            listed)))
                       (cond (entry
                              (pushnew entry matched)
                              (format t "    line ~D, ~A, listed: ~A~%" number how (third entry)))
                             (t
                              (incf unlisted)
                              (format t "    line ~D, ~A, NOT LISTED: ~A~%" number how text)))))))))
    (let ((stale (set-difference listed matched)))
      (dolist (entry stale)
        (format t "  STALE entry of the list, matches no branch: ~S~%" entry))
      (format t "~D of ~D branches taken; ~D listed as out of reach; ~D not listed; ~D stale ~
                 entr~:*~[ies~;y~:;ies~]; tests ~:[FAILED~;passed~].~%"
              branches-taken branches (length matched) unlisted (length stale) tests-passed)
      (and tests-passed (zerop unlisted) (null stale)))))

;;; Compile both systems with coverage recording, away from the usual
;;; compiled files, then measure.

(push *root* asdf:*central-registry*)
(asdf:initialize-output-translations
 `(:output-translations (t ,(namestring (under-root "coverage/fasl/"))) :ignore-inherited-configuration))
(declaim (optimize sb-cover:store-coverage-data))
(asdf:load-system "cl-structural-diff/tests" :force t)
(declaim (optimize (sb-cover:store-coverage-data 0)))

(let ((passed (main)))
  (format t "~&~:[COVERAGE-FAILED~;CL-STRUCTURAL-DIFF-COVERAGE-PASSED~]~%" passed)
  (finish-output)
  (uiop:quit (if passed 0 1)))

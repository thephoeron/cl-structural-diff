;;;; tests/tools/deliberate-breaks.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Shows that the checks can fail.  The table in
;;;; tests/tools/break-table.lisp lists deliberate breaks: each is one
;;;; change to the text of a source file, with the checks that must then
;;;; fail.  This script applies the breaks one at a time:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/deliberate-breaks.lisp
;;;;
;;;; For each break it copies the sources to a directory of their own under
;;;; .breaks/, makes the change in the copy, and runs the copy's
;;;; tests/tools/run-tests.lisp in a fresh SBCL that has loaded nothing
;;;; else.  The checkout itself is never changed, and nothing of one break
;;;; reaches the next.  A break is caught when every check it names is
;;;; reported as failed and the run does not end with status 0.
;;;;
;;;; The script passes, with exit status 0, only when
;;;;   - the sources as they stand pass (the same run, with no change);
;;;;   - every break still applies: its old text occurs exactly once;
;;;;   - every break is caught;
;;;;   - every check a break names exists; and
;;;;   - every check of the suite is named by at least one break, so each
;;;;     check has been seen to fail.
;;;;
;;;; It is written in Common Lisp with no library.  Starting another Lisp
;;;; and deleting a directory are outside the standard, so those two steps
;;;; use SBCL's own SB-EXT:RUN-PROGRAM and SB-EXT:DELETE-DIRECTORY, and the
;;;; script runs on SBCL only.

(defpackage #:cl-structural-diff/breaks
  (:use #:cl))

(in-package #:cl-structural-diff/breaks)

(defparameter *root*
  (make-pathname :name nil :type nil :version nil
                 :directory (butlast (pathname-directory *load-truename*) 2)
                 :defaults *load-truename*)
  "The top of the checkout: two directories above this file.")

(defparameter *jobs* 4
  "How many breaks are run at the same time.")

(defparameter *passed-line* "CL-STRUCTURAL-DIFF-TESTS-PASSED"
  "The line the runner prints when every check passed.")

(defun under (directory relative)
  "The pathname RELATIVE, a string, under DIRECTORY."
  (merge-pathnames relative directory))

;;; Files.

(defun file-string (pathname)
  "The whole text of the file PATHNAME."
  (with-open-file (in pathname :external-format :utf-8)
    (let* ((text (make-string (file-length in)))
           (end (read-sequence text in)))
      (subseq text 0 end))))

(defun write-file-string (text pathname)
  "Write TEXT as the whole of the file PATHNAME."
  (ensure-directories-exist pathname)
  (with-open-file (out pathname :direction :output :if-exists :supersede
                                :external-format :utf-8)
    (write-string text out)))

(defun copy-file-octets (from to)
  "Copy the file FROM to TO octet for octet, so that a file that is not
UTF-8, such as tests/fixtures/not-utf-8.lisp, is copied as it is."
  (ensure-directories-exist to)
  (with-open-file (in from :element-type '(unsigned-byte 8))
    (with-open-file (out to :direction :output :if-exists :supersede
                            :element-type '(unsigned-byte 8))
      (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
        (read-sequence octets in)
        (write-sequence octets out)))))

(defun file-lines (pathname)
  "The lines of the file PATHNAME, or the empty list if there is no such file."
  (with-open-file (in pathname :if-does-not-exist nil)
    (and in
         (loop for line = (read-line in nil)
               while line
               collect line))))

(defun source-files ()
  "The files a run needs, each as a name from the top of the checkout: the
system definition, every Lisp file under src/, bin/ and tests/, and the
fixtures."
  (cons "cl-structural-diff.asd"
        (loop for pattern in '("src/**/*.lisp" "bin/*.lisp" "tests/**/*.lisp" "tests/fixtures/*.html"
                                "tests/fixtures/*.txt")
              append (mapcar (lambda (pathname)
                               (enough-namestring pathname (truename *root*)))
                             (directory (under *root* pattern))))))

(defun occurrences (old text)
  "How many times the string OLD occurs in TEXT."
  (loop for start = (search old text) then (search old text :start2 (1+ start))
        while start
        count t))

;;; The table.

(defun read-table ()
  "The table of breaks.  Each entry is a list of a description, a file, the
old text, the new text, the list of checks that must fail, and options."
  (with-open-file (in (under *root* "tests/tools/break-table.lisp") :external-format :utf-8)
    (let ((*read-eval* nil))
      (read in))))

;;; One run.

(defstruct run
  "One run of the tests in a copy of the sources.  ENTRY is the break, or
NIL for the sources as they stand.  PROBLEM says why the run could not be
started, if it could not."
  number entry directory output process problem)

(defun prepare (number entry)
  "Copy the sources to a directory of their own, make the change of ENTRY
in the copy, and return the run, not yet started."
  (let* ((directory (under *root* (format nil ".breaks/~3,'0D/" number)))
         (run (make-run :number number :entry entry :directory directory
                        :output (under *root* (format nil ".breaks/~3,'0D.out" number)))))
    (dolist (name (source-files))
      (copy-file-octets (under *root* name) (under directory name)))
    (when entry
      (destructuring-bind (description file old new &rest rest) entry
        (declare (ignore description rest))
        (let* ((text (file-string (under directory file)))
               (count (occurrences old text)))
          (if (= count 1)
              (let ((at (search old text)))
                (write-file-string (concatenate 'string (subseq text 0 at) new
                                                (subseq text (+ at (length old))))
                                   (under directory file)))
              (setf (run-problem run)
                    (format nil "its old text occurs ~D times in ~A, not once" count file))))))
    run))

(defun start (run)
  "Start a fresh SBCL on the tests of RUN's copy, unless the run has a
problem already."
  (unless (run-problem run)
    (setf (run-process run)
          (sb-ext:run-program
           sb-ext:*runtime-pathname*
           (list "--core" (namestring sb-ext:*core-pathname*)
                 "--non-interactive" "--no-sysinit" "--no-userinit"
                 "--eval" "(require \"asdf\")"
                 ;; Compiled files stay inside the copy and go with it.
                 "--eval" "(asdf:disable-output-translations)"
                 "--load" (namestring (under (run-directory run) "tests/tools/run-tests.lisp")))
           :input nil :output (run-output run) :if-output-exists :supersede
           :error :output :wait nil)))
  run)

(defun checks-reported (lines prefix)
  "The checks of the report LINES whose line starts with PREFIX."
  (loop for line in lines
        when (eql 0 (search prefix line))
          collect (subseq line (length prefix))))

(defun finish (run)
  "Wait for RUN to end and return what it showed: the exit status, whether
the line for a pass was printed, the checks that passed, the checks that
failed and every line of the output."
  (when (run-process run)
    (sb-ext:process-wait (run-process run)))
  (let ((lines (file-lines (run-output run))))
    (list (and (run-process run) (sb-ext:process-exit-code (run-process run)))
          (and (member *passed-line* lines :test #'string=) t)
          (checks-reported lines "ok   ")
          (checks-reported lines "FAIL ")
          lines)))

(defun run-batch (numbered-entries)
  "Run the tests once for each of NUMBERED-ENTRIES, lists of a number and
an entry, at most *JOBS* at a time.  Return, for each, a list of the run and
what it showed."
  (loop while numbered-entries
        append (let ((runs (loop repeat *jobs*
                                 while numbered-entries
                                 collect (let ((next (pop numbered-entries)))
                                           (start (prepare (first next) (second next)))))))
                 (loop for run in runs
                       collect (list run (finish run))))))

;;; Judging.

(defun judge (entry shown problem known-checks)
  "What is wrong with the run of the break ENTRY that showed SHOWN, as a
list of lines; the empty list if the break was caught."
  (destructuring-bind (description file old new must-fail &rest options) entry
    (declare (ignore description file old new))
    (destructuring-bind (status passed-line passed failed lines) shown
      ;; A break in the words of the report changes how a failed check is
      ;; printed, so its entry says how: (:FAIL-MARKER "...").
      (let ((marker (find-if (lambda (option)
                               (and (consp option) (eq (first option) :fail-marker)))
                             options)))
        (when marker
          (setf failed (checks-reported lines (second marker)))))
      (append
       (and problem (list problem))
       (and (not problem) (null passed) (null failed)
            (list "the tests did not get as far as a report"))
       (and (null must-fail)
            (list "it names no check"))
       (loop for check in must-fail
             unless (member check known-checks :test #'string=)
               collect (format nil "it names a check the suite does not have: ~A" check))
       (loop for check in must-fail
             when (and (member check known-checks :test #'string=)
                       (not (member check failed :test #'string=)))
               collect (format nil "this check did not fail: ~A" check))
       ;; A break in the code that turns results into the verdict can't be
       ;; expected to change the verdict, so its entry says :VERDICT-BROKEN
       ;; and only its failed checks are asked for.
       (and (not problem) (not (member :verdict-broken options))
            (or (eql status 0) passed-line)
            (list (format nil "the run ended as a pass (status ~D~:[~;, and the line for a pass~])"
                          status passed-line)))))))

(defun main ()
  "Run the sources as they stand, then every break.  True if all is well."
  (let* ((table (read-table))
         (results (run-batch (cons (list 0 nil)
                                   (loop for entry in table
                                         for number from 1
                                         collect (list number entry)))))
         (baseline (second (first results)))
         (known-checks (third baseline))
         (named '())
         (problems 0))
    (destructuring-bind (status passed-line passed failed &rest rest) baseline
      (declare (ignore rest))
      (format t "~&The sources as they stand: ~D check~:P passed, ~D failed, status ~D.~%"
              (length passed) (length failed) status)
      (unless (and (eql status 0) passed-line passed (null failed))
        (incf problems)
        (format t "  PROBLEM: the sources as they stand do not pass, so no break can be judged.~%")))
    (loop for (run shown) in (rest results)
          do (let* ((entry (run-entry run))
                    (wrong (judge entry shown (run-problem run) known-checks))
                    (others (set-difference (fourth shown) (fifth entry) :test #'string=)))
               (dolist (check (fifth entry))
                 (pushnew check named :test #'string=))
               (format t "~:[MISSED~;caught~] ~3D  ~A (~A)~%"
                       (null wrong) (run-number run) (first entry) (second entry))
               (dolist (line wrong)
                 (incf problems)
                 (format t "            PROBLEM: ~A~%" line))
               (format t "~@[            failed as well: ~{~A~^ | ~}~%~]" others)))
    (let ((never-named (set-difference known-checks named :test #'string=)))
      (dolist (check never-named)
        (incf problems)
        (format t "PROBLEM: no break names this check: ~A~%" check))
      (format t "~&~D break~:P, ~D check~:P, ~D of them named by a break, ~D problem~:P.~%"
              (length table) (length known-checks)
              (- (length known-checks) (length never-named)) problems))
    (zerop problems)))

(when (probe-file (under *root* ".breaks/"))
  (sb-ext:delete-directory (under *root* ".breaks/") :recursive t))

(let ((passed (main)))
  (sb-ext:delete-directory (under *root* ".breaks/") :recursive t)
  (format t "~&~:[DELIBERATE-BREAKS-FAILED~;CL-STRUCTURAL-DIFF-BREAKS-CAUGHT~]~%" passed)
  (finish-output)
  (sb-ext:exit :code (if passed 0 1)))

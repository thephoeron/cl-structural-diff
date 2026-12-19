;;;; tests/harness/harness.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The harness: named groups of checks, seeded trials, self-tests, plain
;;;; reports and the verdict.
;;;;
;;;; A group is a named body of checks.  Running it gives one result per
;;;; check.  An error that escapes a group counts as one failed check, so a
;;;; broken group can't hide the others.
;;;;
;;;; A self-test is a named body that passes when it returns true.  The
;;;; self-tests test the harness, and they are judged by a few lines that
;;;; share nothing with the code that judges a check (SELF-TEST-RESULT
;;;; below).  The group named BOOTSTRAP, in tests/bootstrap.lisp, tests
;;;; those few lines through ordinary checks in turn.  So one fault in
;;;; either half is seen by the other.
;;;;
;;;; Failures are printed with FORMAT and nothing else, never through the
;;;; library's own diff: a diff bug could then hide itself.

(in-package #:cl-structural-diff/harness)

;;; Results.

(defstruct (result (:copier nil) (:predicate nil))
  "The outcome of one check.  GROUP is the name of its group, DESCRIPTION
the check's own text, PASSED-P true or false, FORM what was evaluated,
DETAIL a list of lines that say more about a failure, and TRIALS, for
seeded trials, a list with (seed size) for every trial that was run, in
order."
  group description passed-p form detail trials)

(defvar *seed* 20261218
  "The seed every check with trials starts from.  Each such check mixes it
with its group's name and its own description.")

(defvar *group* nil
  "The name of the group that is running, or NIL.")

(defvar *results* '()
  "The results of the group that is running, newest first.")

(defvar *current-check* nil
  "The description of the check that is being evaluated, or NIL.")

(defvar *current-trial* nil
  "The list (seed size) of the trial that is being evaluated, or NIL.")

(defun record (description passed-p form &key detail trials)
  "Add a result for the check DESCRIPTION to the running group's results,
and return PASSED-P."
  (push (make-result :group *group* :description description :passed-p passed-p
                     :form form :detail detail :trials trials)
        *results*)
  passed-p)

;;; Checks.

(defun record-check (description thunk form)
  "Call THUNK and record a check that passed if it returned true."
  (setf *current-check* description)
  (let ((value (funcall thunk)))
    (setf *current-check* nil)
    (record description (not (null value)) form)))

(defmacro check (description form)
  "A check named by the string DESCRIPTION: it passes when FORM returns
true.  An error in FORM is not caught here: it escapes the group, which
counts it as one failed check."
  `(record-check ,description (lambda () ,form) ',form))

(defun record-none (description thunk form)
  "Call THUNK and record a check that passed if it returned the empty
list.  Each item it returned otherwise becomes a line of the detail."
  (setf *current-check* description)
  (let ((items (funcall thunk)))
    (setf *current-check* nil)
    (record description (null items) form
            :detail (mapcar #'princ-to-string items))))

(defmacro check-none (description form)
  "A check named by the string DESCRIPTION: it passes when FORM returns the
empty list.  FORM returns a list of problems, and a failure prints each of
them on a line."
  `(record-none ,description (lambda () ,form) ',form))

(defun signals-p (type thunk)
  "True if calling THUNK, a function of no arguments, signals a condition
of type TYPE.  The call is abandoned at that point.  False if THUNK returns
without signalling one.  A condition of another type is left alone, so an
error of another type escapes."
  (block signalled
    (handler-bind ((condition (lambda (condition)
                                (when (typep condition type)
                                  (return-from signalled t)))))
      (funcall thunk))
    nil))

;;; Seeded trials.

(defun trial-seeds (seed count)
  "COUNT seeds for trials, taken in order from the generator seeded with
SEED."
  (let ((rng (make-rng seed)))
    (loop repeat count collect (rng-next rng))))

(defun trial-size (index count max-size)
  "The size of trial number INDEX, counted from 0, out of COUNT: sizes rise
from 0 for the first trial to MAX-SIZE for the last."
  (floor (* index max-size) (max 1 (1- count))))

(defun run-trial (function seed size)
  "Run one trial: call FUNCTION with a new generator seeded with SEED and
with SIZE, and return what it returns.  A trial that failed replays this
way from the seed and size its result gives."
  (funcall function (make-rng seed) size))

(defun check-seed (description)
  "The seed of the check DESCRIPTION in the running group, under *SEED*."
  (logxor (ldb (byte 64 0) *seed*)
          (string-seed (concatenate '(vector character) (string *group*) "/" description))))

(defun record-trials (description function form count max-size)
  "Run up to COUNT trials of FUNCTION, smallest size first, stopping at the
first that returns false, and record one check with the seed and size of
every trial that was run."
  (unless (typep count '(integer 1))
    (error 'type-error :datum count :expected-type '(integer 1)))
  (setf *current-check* description)
  (let ((run '())
        (failure nil))
    (loop for seed in (trial-seeds (check-seed description) count)
          for index from 0
          do (setf *current-trial* (list seed (trial-size index count max-size)))
             (push *current-trial* run)
             (unless (run-trial function seed (second *current-trial*))
               (setf failure *current-trial*)
               (return)))
    (setf *current-check* nil
          *current-trial* nil)
    (record description (null failure) form
            :trials (reverse run)
            :detail (and failure
                         (list (format nil "trial ~D of ~D failed: seed ~D, size ~D"
                                       (length run) count (first failure) (second failure)))))))

(defmacro check-trials (description (rng size &key (count 100) (max-size 20)) &body body)
  "A check named by the string DESCRIPTION that runs COUNT trials of BODY.
In each trial RNG is bound to a generator with the trial's own seed and
SIZE to the trial's size, which rises from 0 to MAX-SIZE.  The check passes
when BODY returns true in every trial, and it stops at the first trial
where BODY returns false.  Its result records the seed and size of every
trial that was run."
  `(record-trials ,description
                  (lambda (,rng ,size) (declare (ignorable ,rng ,size)) ,@body)
                  ',body ,count ,max-size))

;;; Groups and self-tests.

(defvar *groups* '()
  "The groups, in the order they were first defined.  Each is a list of a
name (a symbol), a function of no arguments that runs the checks, and the
body the function was made from.")

(defvar *self-tests* '()
  "The self-tests, in the order they were first defined.  Each is a list of
a name (a string), a function of no arguments that returns true when the
self-test passes, and the body the function was made from.")

(defun register (name function body registry)
  "REGISTRY with the entry for NAME added at the end, or put in the place
of the entry that had that name."
  (let ((entry (list name function body))
        (old (assoc name registry :test #'equal)))
    (if old
        (substitute entry old registry)
        (append registry (list entry)))))

(defmacro define-group (name &body body)
  "Define the group of checks named by the symbol NAME.  BODY is run when
the group is; its checks are made with CHECK, CHECK-NONE and CHECK-TRIALS.
Defining a group again replaces it and keeps its place."
  `(progn
     (setf *groups* (register ',name (lambda () ,@body) ',body *groups*))
     ',name))

(defmacro define-self-test (name &body body)
  "Define the self-test named by the string NAME.  It passes when BODY
returns true.  Defining a self-test again replaces it and keeps its place."
  `(progn
     (setf *self-tests* (register ,name (lambda () ,@body) ',body *self-tests*))
     ,name))

(defun find-test (name &key (groups *groups*) (self-tests *self-tests*))
  "The entry of the group or the self-test named NAME: a list of the name,
its function and its body.  NIL if there is none."
  (or (assoc name groups :test #'equal)
      (assoc name self-tests :test #'equal)))

(defun condition-line (condition)
  "One line that names the type of CONDITION and gives its report."
  (format nil "~(~A~): ~A" (type-of condition) condition))

(defun call-as-group (name function)
  "Run FUNCTION, a function of no arguments, as the group named NAME, and
return its results, oldest first.  An error, or any other serious
condition, that escapes FUNCTION ends the group and counts as one failed
check, named after the check that was being evaluated."
  (let ((*group* name)
        (*results* '())
        (*current-check* nil)
        (*current-trial* nil))
    (handler-case (funcall function)
      (serious-condition (condition)
        (record (or *current-check* "(outside any check)") nil nil
                :detail (list "an error escaped the group"
                              (condition-line condition)
                              (format nil "~:[outside any trial~;in the trial with seed ~{~D, size ~D~}~]"
                                      *current-trial* *current-trial*)))))
    (reverse *results*)))

(defun run-groups (&optional (groups *groups*))
  "Run every group of GROUPS in order and return all their results."
  (loop for (name function) in groups
        append (call-as-group name function)))

(defun self-test-result (name function body)
  "Run one self-test and return its result.  It passes when FUNCTION
returns true; an error counts as a failure.  This is written without
RECORD, RECORD-CHECK and CALL-AS-GROUP on purpose: it judges the tests of
those functions, so it does not rely on them."
  (handler-case
      (make-result :group :self-test :description name :form body
                   :passed-p (not (null (funcall function))))
    (serious-condition (condition)
      (make-result :group :self-test :description name :form body :passed-p nil
                   :detail (list "an error escaped the self-test"
                                 (condition-line condition))))))

(defun run-self-tests (&optional (self-tests *self-tests*))
  "Run every self-test of SELF-TESTS in order and return their results."
  (loop for (name function body) in self-tests
        collect (self-test-result name function body)))

;;; Reports and the verdict.

(defun report (results &optional (stream *standard-output*))
  "Print RESULTS to STREAM: a line for each check, the form and the detail
of each failure, and the counts.  Return RESULTS."
  (let ((*print-pretty* nil)
        (*print-readably* nil)
        (*print-length* nil)
        (*print-level* nil))
    (dolist (result results)
      (format stream "~&~:[FAIL~;ok  ~] ~(~A~): ~A~%"
              (result-passed-p result) (result-group result) (result-description result))
      (unless (result-passed-p result)
        (format stream "~@[       form: ~S~%~]~{       ~A~%~}"
                (result-form result) (result-detail result))))
    (format stream "~&~D check~:P: ~D passed, ~D failed.~%"
            (length results)
            (count-if #'result-passed-p results)
            (count-if-not #'result-passed-p results)))
  results)

(defun all-passed-p (results)
  "True if RESULTS holds at least one result and every result passed.  A
run with no results does not pass."
  (and (not (null results))
       (every #'result-passed-p results)))

(defun exit-code (results)
  "The exit status for a run that gave RESULTS: 0 if they all passed, 1
otherwise."
  (if (all-passed-p results) 0 1))

(defun run-all (&key (self-tests *self-tests*) (groups *groups*) (seed *seed*)
                     (stream *standard-output*))
  "Run SELF-TESTS first and then, only if every one of them passed, GROUPS,
with *SEED* bound to SEED.  Print the report to STREAM and return the
results.  When a self-test fails the harness can't be trusted, so no group
is run and the report says so."
  (let* ((*seed* seed)
         (own (run-self-tests self-tests))
         (trusted (all-passed-p own))
         (results (if trusted
                      (append own (run-groups groups))
                      own)))
    (report results stream)
    (format stream "~&Seed ~D.~:[~%The harness failed its own tests, so no group was run.~;~]~%"
            seed trusted)
    results))

(define-condition tests-failed (error)
  ((failed :initarg :failed :reader tests-failed-count)
   (total :initarg :total :reader tests-total-count))
  (:report (lambda (condition stream)
             (format stream "~D of ~D check~:P did not pass."
                     (tests-failed-count condition) (tests-total-count condition))))
  (:documentation "Signalled by RUN-ALL-OR-FAIL when a run did not pass."))

(defun run-all-or-fail (&rest options)
  "Run as RUN-ALL does, with the same OPTIONS.  Return true if the run
passed, and signal an error of type TESTS-FAILED if it did not."
  (let ((results (apply #'run-all options)))
    (unless (all-passed-p results)
      (error 'tests-failed :failed (count-if-not #'result-passed-p results)
                           :total (length results)))
    t))

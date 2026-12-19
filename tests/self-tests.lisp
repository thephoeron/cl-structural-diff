;;;; tests/self-tests.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The harness's tests of itself.  They run before every group, and no
;;;; group runs unless they all pass.  Each passes when its body returns
;;;; true, and each is judged by SELF-TEST-RESULT, which shares no code
;;;; with CHECK or CALL-AS-GROUP.  Each body is one comparison of what was
;;;; seen with what was expected, so a self-test can't pass by taking an
;;;; early way out.

(in-package #:cl-structural-diff/tests)

;;; The random number generator.

;; The first set is the stream of Vigna's splitmix64.c from seed 0, the
;; second the stream from seed 1234567.
(define-self-test "rng: known answers of SplitMix64"
  (equal (list (let ((rng (make-rng 0)))
                 (list (rng-next rng) (rng-next rng) (rng-next rng)))
               (let ((rng (make-rng 1234567)))
                 (list (rng-next rng) (rng-next rng) (rng-next rng) (rng-next rng)
                       (rng-next rng))))
         '((#xE220A8397B1DCDAF #x6E789E6AA1B965F4 #x06C45D188009454F)
           (6457827717110365317 3203168211198807973 9817491932198370423
            4593380528125082431 16408922859458223821))))

;; Seeds that are equal modulo 2^64 give one stream, and all 64 bits of a
;; seed count: 0 and 2^63 give different streams.
(define-self-test "rng: the seed counts modulo 2^64, all 64 bits of it"
  (equal (list (= (rng-next (make-rng (+ 5 (expt 2 64)))) (rng-next (make-rng 5)))
               (= (rng-next (make-rng -1)) (rng-next (make-rng (1- (expt 2 64)))))
               (= (rng-next (make-rng (expt 2 63))) (rng-next (make-rng 0))))
         '(t t nil)))

(define-self-test "rng-below: stays in range and reaches every value"
  (let ((rng (make-rng 42))
        (seen (make-array 7 :initial-element 0)))
    (dotimes (index 700)
      (incf (aref seen (rng-below rng 7))))
    (equal (list (reduce #'+ seen) (count 0 seen))
           '(700 0))))

(define-self-test "rng-below: the smallest and the largest limit"
  (equal (list (rng-below (make-rng 9) 1)
               (rng-below (make-rng 9) (expt 2 64)))
         (list 0
               (rng-next (make-rng 9)))))

;; From seed 0 the first value is above 2^63 + 1 and the second is below
;; it.  With that limit there is one whole multiple, so the first value is
;; thrown away and the second is the answer.
(define-self-test "rng-below: throws away a value past the last whole multiple"
  (equal (rng-below (make-rng 0) (1+ (expt 2 63)))
         #x6E789E6AA1B965F4))

(define-self-test "rng-below: refuses a limit out of range"
  (equal (list (signals-p 'type-error (lambda () (rng-below (make-rng 1) 0)))
               (signals-p 'type-error (lambda () (rng-below (make-rng 1) (1+ (expt 2 64)))))
               (signals-p 'type-error (lambda () (rng-below (make-rng 1) 2.5))))
         '(t t t)))

;; The answers are the published test vectors of FNV-1a with 64 bits.
(define-self-test "string-seed: known answers of FNV-1a"
  (equal (list (string-seed "") (string-seed "a") (string-seed "foobar"))
         '(#xCBF29CE484222325 #xAF63DC4C8601EC8C #x85944171F73967E8)))

;;; Checks.

(define-self-test "check: passes on true, fails on false, keeps the order"
  (equal (mapcar (lambda (result)
                   (list (result-group result) (result-description result)
                         (result-passed-p result)))
                 (call-as-group 'g (lambda ()
                                     (check "a" t)
                                     (check "b" nil)
                                     (check "c" 7))))
         '((g "a" t) (g "b" nil) (g "c" t))))

(define-self-test "check: records its form unevaluated"
  (equal (result-form (first (call-as-group 'g (lambda () (check "a" (= 1 2))))))
         '(= 1 2)))

(define-self-test "check: returns whether it passed"
  (let ((returned '()))
    (call-as-group 'g (lambda ()
                        (setf returned (list (check "a" 5) (check "b" nil)))))
    (equal returned '(t nil))))

(define-self-test "check-none: passes on the empty list and lists the problems otherwise"
  (equal (mapcar (lambda (result)
                   (list (result-passed-p result) (result-detail result)))
                 (call-as-group 'g (lambda ()
                                     (check-none "a" '())
                                     (check-none "b" (list "one" 2 "three")))))
         '((t ()) (nil ("one" "2" "three")))))

(define-self-test "signals-p: sees the condition it is asked about"
  (equal (list (signals-p 'error (lambda () (error 'probe-error)))
               (signals-p 'probe-error (lambda () (error 'probe-error)))
               (signals-p 'probe-note (lambda () (signal 'probe-note)))
               (signals-p 'error (lambda () 1))
               (signals-p 'error (lambda () (signal 'probe-note))))
         '(t t t nil nil)))

(define-self-test "signals-p: leaves other conditions alone"
  (signals-p 'probe-error
             (lambda () (signals-p 'probe-note (lambda () (error 'probe-error))))))

;;; Seeded trials.

(define-self-test "check-trials: sizes rise from 0 to the largest"
  (equal (mapcar #'second
                 (result-trials
                  (first (call-as-group 'g (lambda ()
                                             (check-trials "t" (rng size :count 5 :max-size 8)
                                               t))))))
         '(0 2 4 6 8)))

(define-self-test "check-trials: the default is 100 trials up to size 20"
  (let ((sizes (mapcar #'second
                       (result-trials
                        (first (call-as-group 'g (lambda ()
                                                   (check-trials "t" (rng size) t))))))))
    (equal (list (length sizes) (first sizes) (first (last sizes))
                 (equal sizes (sort (copy-list sizes) #'<)))
           '(100 0 20 t))))

(define-self-test "check-trials: one trial has size 0"
  (equal (mapcar #'second
                 (result-trials
                  (first (call-as-group 'g (lambda ()
                                             (check-trials "t" (rng size :count 1) t))))))
         '(0)))

(define-self-test "check-trials: the body gets the trial's generator and size"
  (let* ((seen '())
         (result (first (call-as-group 'g (lambda ()
                                            (check-trials "t" (rng size :count 4 :max-size 9)
                                              (push (list (rng-next rng) size) seen)))))))
    (equal (reverse seen)
           (mapcar (lambda (trial)
                     (list (rng-next (make-rng (first trial))) (second trial)))
                   (result-trials result)))))

(define-self-test "check-trials: stops at the first failure and says which trial"
  (let ((result (first (call-as-group 'g (lambda ()
                                           (check-trials "t" (rng size :count 5 :max-size 8)
                                             (< size 3)))))))
    (equal (list (result-passed-p result)
                 (mapcar #'second (result-trials result))
                 (result-detail result))
           (list nil
                 '(0 2 4)
                 (list (format nil "trial 3 of 5 failed: seed ~D, size 4"
                               (first (third (result-trials result)))))))))

(define-self-test "check-trials: a failed trial replays from its seed and size"
  (let* ((property (lambda (rng size)
                     (declare (ignore size))
                     (< (rng-below rng 4) 3)))
         (result (let ((*seed* 1))
                   (first (call-as-group 'g (lambda ()
                                              (check-trials "t" (rng size)
                                                (funcall property rng size)))))))
         (replayed (mapcar (lambda (trial)
                             (run-trial property (first trial) (second trial)))
                           (result-trials result))))
    (equal (list (result-passed-p result) (count nil replayed) (first (last replayed)))
           '(nil 1 nil))))

(define-self-test "check-trials: seeds depend on the seed, the group and the description"
  (flet ((seeds (group description seed)
           (let ((*seed* seed))
             (mapcar #'first
                     (result-trials
                      (first (call-as-group group (lambda ()
                                                    (check-trials description (rng size :count 3)
                                                      t)))))))))
    (let ((seeds (seeds 'g "x" 1)))
      (equal (list (equal seeds (seeds 'g "x" 1))
                   (equal seeds (seeds 'g "y" 1))
                   (equal seeds (seeds 'h "x" 1))
                   (equal seeds (seeds 'g "x" 2))
                   (length (remove-duplicates seeds)))
             '(t nil nil nil 3)))))

(define-self-test "check-trials: refuses a count below 1"
  (signals-p 'type-error (lambda () (check-trials "t" (rng size :count 0) t))))

;;; Groups.

(define-self-test "groups: an escaped error is one failed check and ends the group"
  (let ((results (call-as-group 'g (lambda ()
                                     (check "a" t)
                                     (check "b" (error 'probe-error))
                                     (check "c" t)))))
    (equal (list (summary results) (result-detail (second results)))
           '(((g "a" t) (g "b" nil))
             ("an error escaped the group" "probe-error: boom" "outside any trial")))))

(define-self-test "groups: an error outside any check is named so"
  (equal (summary (call-as-group 'g (lambda ()
                                      (check "a" t)
                                      (error 'probe-error))))
         '((g "a" t) (g "(outside any check)" nil))))

(define-self-test "groups: an error in a trial names the trial's seed and size"
  (let ((passing (first (call-as-group 'g (lambda ()
                                            (check-trials "t" (rng size :count 5 :max-size 8)
                                              t)))))
        (failing (first (call-as-group 'g (lambda ()
                                            (check-trials "t" (rng size :count 5 :max-size 8)
                                              (or (< size 4) (error 'probe-error))))))))
    (equal (list (result-description failing) (result-passed-p failing)
                 (result-trials failing) (result-detail failing))
           (list "t" nil '()
                 (list "an error escaped the group"
                       "probe-error: boom"
                       (format nil "in the trial with seed ~D, size 4"
                               (first (third (result-trials passing)))))))))

(define-self-test "groups: a serious condition that is not an error is caught too"
  (equal (summary (call-as-group 'g (lambda ()
                                      (check "a" (error 'probe-serious))
                                      (check "b" t))))
         '((g "a" nil))))

(define-self-test "groups: a condition that is not serious does not end the group"
  (equal (summary (call-as-group 'g (lambda ()
                                      (check "a" (equal (list (signal 'probe-note)) '(nil)))
                                      (check "b" t))))
         '((g "a" t) (g "b" t))))

(define-self-test "define-group: keeps the order and replaces in place"
  (let ((*groups* '())
        (returned '()))
    (push (define-group first-group (check "a" t)) returned)
    (push (define-group second-group (check "b" t)) returned)
    (push (define-group first-group (check "a again" nil)) returned)
    (equal (list returned
                 (mapcar #'first *groups*)
                 (mapcar #'third *groups*)
                 (summary (run-groups))
                 (summary (run-groups (rest *groups*))))
           '((first-group second-group first-group)
             (first-group second-group)
             (((check "a again" nil)) ((check "b" t)))
             ((first-group "a again" nil) (second-group "b" t))
             ((second-group "b" t))))))

(define-self-test "find-test: finds groups by symbol and self-tests by string"
  (let ((groups (list (list 'g 1 2)))
        (self-tests (list (list "s" 3 4))))
    (equal (list (find-test 'g :groups groups :self-tests self-tests)
                 (find-test "s" :groups groups :self-tests self-tests)
                 (find-test 'h :groups groups :self-tests self-tests)
                 (find-test "g" :groups groups :self-tests self-tests)
                 (first (find-test "find-test: finds groups by symbol and self-tests by string")))
           '((g 1 2) ("s" 3 4) nil nil
             "find-test: finds groups by symbol and self-tests by string"))))

;;; Reports and the verdict.

(define-self-test "report: a line per check, the form and detail of a failure, the counts"
  (let* ((results (call-as-group 'g (lambda ()
                                      (check "a" t)
                                      (check "b" (= 1 2))
                                      (check-none "c" (list "x is wrong")))))
         (returned nil)
         (text (with-output-to-string (stream nil :element-type 'character)
                 (with-standard-io-syntax
                   (setf returned (report results stream))))))
    (equal (list text (eq returned results))
           (list (format nil "ok   g: a~@
                              FAIL g: b~@
                              ~7@Tform: (= 1 2)~@
                              FAIL g: c~@
                              ~7@Tform: (LIST \"x is wrong\")~@
                              ~7@Tx is wrong~@
                              3 checks: 1 passed, 2 failed.~%")
                 t))))

(define-self-test "report: one check, and an error that escaped"
  (equal (list (with-output-to-string (stream nil :element-type 'character)
                 (report (call-as-group 'g (lambda () (check "a" t))) stream))
               (with-output-to-string (stream nil :element-type 'character)
                 (report (call-as-group 'g (lambda () (error 'probe-error))) stream)))
         (list (format nil "ok   g: a~@
                            1 check: 1 passed, 0 failed.~%")
               (format nil "FAIL g: (outside any check)~@
                            ~7@Tan error escaped the group~@
                            ~7@Tprobe-error: boom~@
                            ~7@Toutside any trial~@
                            1 check: 0 passed, 1 failed.~%"))))

(define-self-test "verdict: a run passes when it has results and all of them passed"
  (let ((passing (call-as-group 'g (lambda () (check "a" t) (check "b" t))))
        (mixed (call-as-group 'g (lambda () (check "a" t) (check "b" nil)))))
    (equal (list (all-passed-p '()) (all-passed-p passing) (all-passed-p mixed)
                 (exit-code '()) (exit-code passing) (exit-code mixed))
           '(nil t nil 1 0 1))))

(define-self-test "run-all: self-tests first, then the groups, under the seed"
  (let* ((seen '())
         (results nil)
         (text (with-output-to-string (stream nil :element-type 'character)
                 (setf results
                       (run-all :self-tests (list (list "s" (lambda () (push 's seen)) '()))
                                :groups (list (list 'g
                                                    (lambda ()
                                                      (push *seed* seen)
                                                      (check "a" t))
                                                    '()))
                                :seed 7
                                :stream stream)))))
    (equal (list (summary results)
                 seen
                 (ends-with-p text (format nil "2 checks: 2 passed, 0 failed.~%Seed 7.~%")))
           '(((:self-test "s" t) (g "a" t))
             (7 s)
             t))))

(define-self-test "run-all: no group runs when a self-test fails"
  (let* ((seen '())
         (results nil)
         (text (with-output-to-string (stream nil :element-type 'character)
                 (setf results
                       (run-all :self-tests (list (list "s" (lambda () nil) '())
                                                  (list "t" (lambda () t) '()))
                                :groups (list (list 'g (lambda () (push 'g seen)) '()))
                                :seed 7
                                :stream stream)))))
    (equal (list (summary results)
                 seen
                 (ends-with-p text
                              (format nil "Seed 7.~@
                                           The harness failed its own tests, so no group was run.~%")))
           '(((:self-test "s" nil) (:self-test "t" t))
             ()
             t))))

(define-self-test "run-all-or-fail: true on a pass, an error otherwise"
  (flet ((run (value)
           (handler-case
               (run-all-or-fail :self-tests (list (list "s" (lambda () t) '()))
                                :groups (list (list 'g (lambda () (check "a" value)) '()))
                                :stream (make-broadcast-stream))
             (tests-failed (condition)
               (princ-to-string condition)))))
    (equal (list (run t) (run nil))
           '(t "1 of 2 checks did not pass."))))

;;; The table of exported symbols.

(define-self-test "external-symbols: sorted by name, internal ones left out"
  (equal (external-symbols '#:cl-structural-diff/tests/probe)
         '(cl-structural-diff/tests/probe:alpha
           cl-structural-diff/tests/probe:beta
           cl-structural-diff/tests/probe:gamma)))

(define-self-test "mentions-p: walks conses and nothing else"
  (equal (list (mentions-p 'a '(b (c a)))
               (mentions-p 'a '(b (c d)))
               (mentions-p 'a 'a)
               (mentions-p 'a '(b . a))
               (mentions-p 'a "a")
               (mentions-p 'a '(b #(a))))
         '(t nil t t nil nil)))

(defparameter *probe-groups*
  (list (list 'probe-group nil '((cl-structural-diff/tests/probe:alpha)
                                 cl-structural-diff/tests/probe:beta)))
  "A registry of groups for the tests of EXPORT-PROBLEMS.")

(defparameter *probe-self-tests*
  (list (list "probe self-test" nil '(cl-structural-diff/tests/probe:gamma)))
  "A registry of self-tests for the tests of EXPORT-PROBLEMS.")

(defun probe-problems (table)
  "The problems EXPORT-PROBLEMS finds between the probe package and TABLE."
  (export-problems '(#:cl-structural-diff/tests/probe) table
                   :groups *probe-groups* :self-tests *probe-self-tests*))

(define-self-test "export-problems: nothing when every export has a test that mentions it"
  (equal (probe-problems '((cl-structural-diff/tests/probe:alpha probe-group)
                           (cl-structural-diff/tests/probe:beta probe-group)
                           (cl-structural-diff/tests/probe:gamma "probe self-test")))
         '()))

(define-self-test "export-problems: an export with no entry"
  (equal (probe-problems '((cl-structural-diff/tests/probe:alpha probe-group)
                           (cl-structural-diff/tests/probe:gamma "probe self-test")))
         (list (format nil "~S is exported and has no entry in the table"
                       'cl-structural-diff/tests/probe:beta))))

(define-self-test "export-problems: an entry for a symbol that is not exported"
  (equal (probe-problems '((cl-structural-diff/tests/probe:alpha probe-group)
                           (cl-structural-diff/tests/probe:beta probe-group)
                           (cl-structural-diff/tests/probe:gamma "probe self-test")
                           (cl-structural-diff/tests/probe::delta probe-group)))
         (list (format nil "the table lists ~S, which is not exported"
                       'cl-structural-diff/tests/probe::delta)
               (format nil "~S is listed for ~S and never mentions it"
                       'probe-group 'cl-structural-diff/tests/probe::delta))))

(define-self-test "export-problems: an entry that names no test"
  (equal (probe-problems '((cl-structural-diff/tests/probe:alpha)
                           (cl-structural-diff/tests/probe:beta probe-group)
                           (cl-structural-diff/tests/probe:gamma "probe self-test")))
         (list (format nil "the entry for ~S names no test"
                       'cl-structural-diff/tests/probe:alpha))))

(define-self-test "export-problems: an entry that names a test that does not exist"
  (equal (probe-problems '((cl-structural-diff/tests/probe:alpha probe-group)
                           (cl-structural-diff/tests/probe:beta no-such-group)
                           (cl-structural-diff/tests/probe:gamma "probe self-test")))
         (list (format nil "the entry for ~S names ~S, which is not a group or a self-test"
                       'cl-structural-diff/tests/probe:beta 'no-such-group))))

(define-self-test "export-problems: a test that never mentions the symbol"
  (equal (probe-problems '((cl-structural-diff/tests/probe:alpha probe-group)
                           (cl-structural-diff/tests/probe:beta "probe self-test")
                           (cl-structural-diff/tests/probe:gamma "probe self-test")))
         (list (format nil "~S is listed for ~S and never mentions it"
                       "probe self-test" 'cl-structural-diff/tests/probe:beta))))

(define-self-test "export-problems: the registries default to the real ones"
  (let ((*groups* *probe-groups*)
        (*self-tests* *probe-self-tests*))
    (equal (export-problems '(#:cl-structural-diff/tests/probe)
                            '((cl-structural-diff/tests/probe:alpha probe-group)
                              (cl-structural-diff/tests/probe:beta probe-group)
                              (cl-structural-diff/tests/probe:gamma "probe self-test")))
           '())))

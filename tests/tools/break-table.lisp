;;;; tests/tools/break-table.lisp

;;;; The table of deliberate breaks.  tests/tools/deliberate-breaks.lisp
;;;; reads this file as data and applies the breaks one at a time, each in
;;;; a copy of the sources and a fresh Lisp.
;;;;
;;;; The file holds one list.  Each entry is
;;;;
;;;;   ("what the break does"
;;;;    "the file, from the top of the checkout"
;;;;    "old text, which must occur in the file exactly once"
;;;;    "new text, put in its place"
;;;;    ("a check that must then fail, as the report prints it" ...)
;;;;    option ...)
;;;;
;;;; A check is named as the report prints it after "ok" or "FAIL": the
;;;; group, a colon, a space and the check's text.  The harness's own tests
;;;; are in the group "self-test".  When one of those fails no group runs,
;;;; so a break in the harness names self-tests only.
;;;;
;;;; There are two options.  :VERDICT-BROKEN is for a break in the code
;;;; that turns results into the verdict.  Such a break can make a failing
;;;; run end as a pass, so for it only the failed checks are asked for.
;;;; (:FAIL-MARKER "text") is for a break in the words of the report: it
;;;; gives the text that then starts the line of a failed check.
;;;;
;;;; Every check of the suite is named by at least one entry.  The script
;;;; fails when one is not.

(;;; The conditions.
 ("diff-fallback is made an error"
  "src/conditions.lisp"
  "(define-condition diff-fallback (structural-diff-condition)"
  "(define-condition diff-fallback (structural-diff-error)"
  ("conditions: diff-fallback is under the root and is not an error, a warning or serious"
   "conditions: diff-fallback reaches a handler, and SIGNAL returns when there is none"))
 ("structural-diff-error is no longer an error"
  "src/conditions.lisp"
  "(structural-diff-condition error)"
  "(structural-diff-condition)"
  ("conditions: structural-diff-error is an error under the root"
   "conditions: structural-diff-error can be signalled, and a handler for the root sees it"))
 ("structural-diff-error leaves the root of the hierarchy"
  "src/conditions.lisp"
  "(structural-diff-condition error)"
  "(error)"
  ("conditions: structural-diff-error is an error under the root"
   "conditions: structural-diff-error can be signalled, and a handler for the root sees it"))
 ("the root of the hierarchy is made an error"
  "src/conditions.lisp"
  "(define-condition structural-diff-condition (condition)"
  "(define-condition structural-diff-condition (error)"
  ("conditions: structural-diff-condition is a condition and not an error"
   "conditions: diff-fallback is under the root and is not an error, a warning or serious"))
 ("the slot for what was fallen back from is filled from the other argument"
  "src/conditions.lisp"
  "(from :initarg :from"
  "(from :initarg :to"
  ("conditions: diff-fallback carries the reason and the two kinds of diff"))
 ("a slot of diff-fallback gets another default"
  "src/conditions.lisp"
  "(reason :initarg :reason :initform nil"
  "(reason :initarg :reason :initform :unknown"
  ("conditions: the slots of diff-fallback default to NIL"))
 ("the report of diff-fallback swaps from and to"
  "src/conditions.lisp"
  "Fell back from ~S to ~S because of ~S."
  "Fell back to ~S from ~S because of ~S."
  ("conditions: diff-fallback reports what fell back, to what, and why"))

 ;;; The packages.
 ("the top-level package leaves out what the conditions package exports"
  "src/cl-structural-diff.lisp"
  "(dolist (name '(#:cl-structural-diff/conditions"
  "(dolist (name '(#:cl-structural-diff/nodes"
  ("packages: the top-level package exports every symbol the layers export"
   "exports: every exported symbol has a test that mentions it"))
 ("the top-level package exports symbols of its own under the layers' names"
  "src/cl-structural-diff.lisp"
  "(export (list symbol) '#:cl-structural-diff)"
  "(progn (shadow (symbol-name symbol) '#:cl-structural-diff) (export (list (find-symbol (symbol-name symbol) '#:cl-structural-diff)) '#:cl-structural-diff))"
  ("packages: the top-level package's symbols are the layers' own symbols"
   "packages: the top-level package exports nothing of its own"))
 ("the top-level package exports a symbol no layer exports"
  "src/cl-structural-diff.lisp"
  "(in-package #:cl-structural-diff)"
  "(in-package #:cl-structural-diff)
(export 'stray)"
  ("packages: the top-level package exports nothing of its own"
   "exports: every exported symbol has a test that mentions it"))
 ("a layer exports a symbol that has no test"
  "src/package.lisp"
  "#:cl-structural-diff/nodes
  (:use #:cl #:cl-structural-diff/conditions)
  (:export)"
  "#:cl-structural-diff/nodes
  (:use #:cl #:cl-structural-diff/conditions)
  (:export #:stray)"
  ("exports: every exported symbol has a test that mentions it"))
 ("a layer uses a package from outside the library"
  "src/package.lisp"
  "#:cl-structural-diff/matching
  (:use #:cl #:cl-structural-diff/conditions)"
  "#:cl-structural-diff/matching
  (:use #:cl #:cl-user #:cl-structural-diff/conditions)"
  ("packages: every package of the library uses only COMMON-LISP and the library"))
 ("a package loses its docstring"
  "src/package.lisp"
  "\"Edit scripts as plain data"
  "nil #+(or) \"Edit scripts as plain data"
  ("packages: every package of the library says what it is for"))
 ;; A library that lacked one of its packages would not load at all.  This
 ;; break stands in for that: the tests are told of one package more.
 ("the tests expect a package the library does not have"
  "tests/packages.lisp"
  "\"CL-STRUCTURAL-DIFF/EDITS\")"
  "\"CL-STRUCTURAL-DIFF/EDITS\" \"CL-STRUCTURAL-DIFF/NO-SUCH-LAYER\")"
  ("packages: every package of the library exists"))
 ("the table lists a test that never mentions the symbol"
  "tests/export-table.lisp"
  "(run-trial \"check-trials: a failed trial replays from its seed and size\")"
  "(run-trial \"check: returns whether it passed\")"
  ("exports: every exported symbol has a test that mentions it"))

 ;;; The system definition.
 ("the library's version is not three numbers"
  "cl-structural-diff.asd"
  "with no dependencies.\"
  :version \"0.0.1\""
  "with no dependencies.\"
  :version \"0.1\""
  ("system: the library's version follows Semantic Versioning"
   "system: the test system has the library's version"))
 ("the test system's version drifts from the library's"
  "cl-structural-diff.asd"
  "and no dependencies.\"
  :version \"0.0.1\""
  "and no dependencies.\"
  :version \"0.0.2\""
  ("system: the test system has the library's version"))
 ("the library gains a dependency"
  "cl-structural-diff.asd"
  ":depends-on ()"
  ":depends-on (\"uiop\")"
  ("system: the library depends on nothing"))
 ("the test system gains a dependency"
  "cl-structural-diff.asd"
  ":depends-on (\"cl-structural-diff\")"
  ":depends-on (\"cl-structural-diff\" \"uiop\")"
  ("system: the test system depends on the library and on nothing else"))
 ("the library's licence changes"
  "cl-structural-diff.asd"
  ":license \"MIT\"
  :homepage"
  ":license \"BSD\"
  :homepage"
  ("system: the system names its author, its maintainer and its licence"))
 ("the check of a version lets a leading zero through"
  "tests/system.lisp"
  "(char/= #\\0 (char string 0))"
  "t"
  ("system: the check of a version tells good ones from bad ones"))

 ;;; The few lines that judge a self-test.  With these broken the
 ;;; self-tests still pass, the groups run, and the group BOOTSTRAP shows
 ;;; the break.
 ("a self-test passes whatever its body returns"
  "tests/harness/harness.lisp"
  ":passed-p (not (null (funcall function))))"
  ":passed-p (progn (funcall function) t))"
  ("bootstrap: a self-test passes when its body returns true and fails when it returns false"
   "bootstrap: run-self-tests judges each self-test, in order"))
 ("an error in a self-test is not caught"
  "tests/harness/harness.lisp"
  "(serious-condition (condition)
      (make-result"
  "(warning (condition)
      (make-result"
  ("bootstrap: an error in a self-test is a failure that says what was signalled"))
 ("only errors are caught in a self-test"
  "tests/harness/harness.lisp"
  "(serious-condition (condition)
      (make-result"
  "(error (condition)
      (make-result"
  ("bootstrap: a serious condition that is not an error fails a self-test too"))
 ("a self-test's result loses its body"
  "tests/harness/harness.lisp"
  "(make-result :group :self-test :description name :form body
                   :passed-p (not"
  "(make-result :group :self-test :description name :form nil
                   :passed-p (not"
  ("bootstrap: a self-test's result keeps its body and has no detail when nothing went wrong"))
 ("run-self-tests runs nothing when it is given no list"
  "tests/harness/harness.lisp"
  "(&optional (self-tests *self-tests*))"
  "(&optional (self-tests '()))"
  ("bootstrap: run-self-tests runs the registered self-tests when it is given none"))
 ("define-self-test does not keep the body"
  "tests/harness/harness.lisp"
  "',body *self-tests*))"
  "'() *self-tests*))"
  ("bootstrap: define-self-test keeps the order, replaces in place and returns the name"
   "exports: every exported symbol has a test that mentions it"))

 ;;; The random number generator.
 ("SplitMix64's increment is off by one"
  "tests/harness/random.lisp"
  "(+ (rng-state rng) #x9E3779B97F4A7C15)"
  "(+ (rng-state rng) #x9E3779B97F4A7C16)"
  ("self-test: rng: known answers of SplitMix64"))
 ("a seed is cut to 63 bits"
  "tests/harness/random.lisp"
  "(%make-rng (ldb (byte 64 0) seed))"
  "(%make-rng (ldb (byte 63 0) seed))"
  ("self-test: rng: the seed counts modulo 2^64, all 64 bits of it"))
 ("rng-below can return its limit"
  "tests/harness/random.lisp"
  "(return (mod value limit))"
  "(return (mod value (1+ limit)))"
  ("self-test: rng-below: stays in range and reaches every value"))
 ("rng-below refuses the limit 1"
  "tests/harness/random.lisp"
  "(unless (typep limit '(integer 1 #x10000000000000000))"
  "(unless (typep limit '(integer 2 #x10000000000000000))"
  ("self-test: rng-below: the smallest and the largest limit"))
 ("rng-below keeps every value"
  "tests/harness/random.lisp"
  "(when (< value bound)"
  "(when (<= 0 value)"
  ("self-test: rng-below: throws away a value past the last whole multiple"))
 ("rng-below does not check its limit"
  "tests/harness/random.lisp"
  "(unless (typep limit '(integer 1 #x10000000000000000))"
  "(unless (typep limit 't)"
  ("self-test: rng-below: refuses a limit out of range"))
 ("FNV-1a's prime is wrong"
  "tests/harness/random.lisp"
  "#x100000001B3"
  "#x100000001B5"
  ("self-test: string-seed: known answers of FNV-1a"))

 ;;; Checks.
 ("a check passes whatever its form returns"
  "tests/harness/harness.lisp"
  "(record description (not (null value)) form)))"
  "(record description t form)))"
  ("self-test: check: passes on true, fails on false, keeps the order"))
 ("a group's results come back newest first"
  "tests/harness/harness.lisp"
  "(reverse *results*)))"
  "*results*))"
  ("self-test: check: passes on true, fails on false, keeps the order"))
 ("a check does not record its form"
  "tests/harness/harness.lisp"
  "(record description (not (null value)) form)))"
  "(record description (not (null value)) nil)))"
  ("self-test: check: records its form unevaluated"))
 ("a check returns false even when it passed"
  "tests/harness/harness.lisp"
  "  passed-p)"
  "  nil)"
  ("self-test: check: returns whether it passed"))
 ("check-none passes whatever its form returns"
  "tests/harness/harness.lisp"
  "(record description (null items) form"
  "(record description t form"
  ("self-test: check-none: passes on the empty list and lists the problems otherwise"))
 ("check-none drops the problems it was given"
  "tests/harness/harness.lisp"
  ":detail (mapcar #'princ-to-string items))))"
  ":detail '())))"
  ("self-test: check-none: passes on the empty list and lists the problems otherwise"))
 ("signals-p takes any condition for the one it was asked about"
  "tests/harness/harness.lisp"
  "(when (typep condition type)"
  "(when (typep condition 'condition)"
  ("self-test: signals-p: sees the condition it is asked about"
   "self-test: signals-p: leaves other conditions alone"))
 ("signals-p is true when nothing was signalled"
  "tests/harness/harness.lisp"
  "    nil))"
  "    t))"
  ("self-test: signals-p: sees the condition it is asked about"))

 ;;; Seeded trials.
 ("the sizes of trials stop short of the largest"
  "tests/harness/harness.lisp"
  "(max 1 (1- count))))"
  "(max 1 count)))"
  ("self-test: check-trials: sizes rise from 0 to the largest"))
 ("the default number of trials is halved"
  "tests/harness/harness.lisp"
  "(count 100) (max-size 20)"
  "(count 50) (max-size 20)"
  ("self-test: check-trials: the default is 100 trials up to size 20"))
 ("a single trial divides by zero"
  "tests/harness/harness.lisp"
  "(floor (* index max-size) (max 1 (1- count)))"
  "(floor (* index max-size) (1- count))"
  ("self-test: check-trials: one trial has size 0"))
 ("a trial's generator is seeded with another seed"
  "tests/harness/harness.lisp"
  "(funcall function (make-rng seed) size))"
  "(funcall function (make-rng (1+ seed)) size))"
  ("self-test: check-trials: the body gets the trial's generator and size"))
 ("trials go on after the first failure"
  "tests/harness/harness.lisp"
  "(return)))"
  "nil))"
  ("self-test: check-trials: stops at the first failure and says which trial"))
 ("the failed trial is numbered one too low"
  "tests/harness/harness.lisp"
  "(length run) count (first failure)"
  "(1- (length run)) count (first failure)"
  ("self-test: check-trials: stops at the first failure and says which trial"))
 ("a trial never fails"
  "tests/harness/harness.lisp"
  "(funcall function (make-rng seed) size))"
  "(progn (funcall function (make-rng seed) size) t))"
  ("self-test: check-trials: a failed trial replays from its seed and size"
   "self-test: check-trials: stops at the first failure and says which trial"))
 ("the seeds of trials ignore *seed*"
  "tests/harness/harness.lisp"
  "(logxor (ldb (byte 64 0) *seed*)"
  "(logxor 0"
  ("self-test: check-trials: seeds depend on the seed, the group and the description"))
 ("the seeds of trials ignore the group"
  "tests/harness/harness.lisp"
  "(string *group*)"
  "\"\""
  ("self-test: check-trials: seeds depend on the seed, the group and the description"))
 ("the seeds of trials ignore the check's description"
  "tests/harness/harness.lisp"
  "\"/\" description)"
  "\"/\")"
  ("self-test: check-trials: seeds depend on the seed, the group and the description"))
 ("check-trials takes a count of 0"
  "tests/harness/harness.lisp"
  "(unless (typep count '(integer 1))"
  "(unless (typep count '(integer 0))"
  ("self-test: check-trials: refuses a count below 1"))

 ;;; Groups.
 ("an error that escapes a group is not caught"
  "tests/harness/harness.lisp"
  "(serious-condition (condition)
        (record (or"
  "(warning (condition)
        (record (or"
  ("self-test: groups: an escaped error is one failed check and ends the group"))
 ("an escaped error is never named after its check"
  "tests/harness/harness.lisp"
  "(record (or *current-check* \"(outside any check)\") nil nil"
  "(record \"(outside any check)\" nil nil"
  ("self-test: groups: an escaped error is one failed check and ends the group"))
 ("a finished check is still taken for the running one"
  "tests/harness/harness.lisp"
  "(setf *current-check* nil)
    (record description (not (null value)) form)))"
  "(record description (not (null value)) form)))"
  ("self-test: groups: an error outside any check is named so"))
 ("an escaped error gives the trial's seed and size the wrong way round"
  "tests/harness/harness.lisp"
  "~;in the trial with seed ~{~D, size ~D~}~]"
  "~;in the trial with size ~{~D, seed ~D~}~]"
  ("self-test: groups: an error in a trial names the trial's seed and size"))
 ("a group catches errors only"
  "tests/harness/harness.lisp"
  "(serious-condition (condition)
        (record (or"
  "(error (condition)
        (record (or"
  ("self-test: groups: a serious condition that is not an error is caught too"))
 ("a group is ended by any condition at all"
  "tests/harness/harness.lisp"
  "(serious-condition (condition)
        (record (or"
  "(condition (condition)
        (record (or"
  ("self-test: groups: a condition that is not serious does not end the group"))
 ("defining a group again adds a second one"
  "tests/harness/harness.lisp"
  "(if old"
  "(if nil"
  ("self-test: define-group: keeps the order and replaces in place"))
 ("run-groups skips the first group"
  "tests/harness/harness.lisp"
  "(loop for (name function) in groups"
  "(loop for (name function) in (rest groups)"
  ("self-test: define-group: keeps the order and replaces in place"))
 ("define-group does not keep the body"
  "tests/harness/harness.lisp"
  "',body *groups*))"
  "'() *groups*))"
  ("self-test: define-group: keeps the order and replaces in place"))
 ("find-test does not look among the groups"
  "tests/harness/harness.lisp"
  "(or (assoc name groups :test #'equal)"
  "(or nil"
  ("self-test: find-test: finds groups by symbol and self-tests by string"))

 ;;; Reports and the verdict.
 ("a failed check is printed in small letters"
  "tests/harness/harness.lisp"
  "~:[FAIL~;ok  ~]"
  "~:[fail~;ok  ~]"
  ("self-test: report: a line per check, the form and detail of a failure, the counts"
   "self-test: report: one check, and an error that escaped")
  (:fail-marker "fail "))
 ("report does not return its results"
  "tests/harness/harness.lisp"
  "  results)

(defun all-passed-p"
  "  nil)

(defun all-passed-p"
  ("self-test: report: a line per check, the form and detail of a failure, the counts"))
 ("the report writes 'checks' for one check"
  "tests/harness/harness.lisp"
  "~D check~:P: ~D passed"
  "~D checks: ~D passed"
  ("self-test: report: one check, and an error that escaped"))
 ("a run with no results passes"
  "tests/harness/harness.lisp"
  "(and (not (null results))"
  "(and t"
  ("self-test: verdict: a run passes when it has results and all of them passed"))
 ("the exit status is the wrong way round"
  "tests/harness/harness.lisp"
  "(if (all-passed-p results) 0 1))"
  "(if (all-passed-p results) 1 0))"
  ("self-test: verdict: a run passes when it has results and all of them passed"))
 ("run-all ignores the seed it was given"
  "tests/harness/harness.lisp"
  "(let* ((*seed* seed)"
  "(let* ((*seed* *seed*)"
  ("self-test: run-all: self-tests first, then the groups, under the seed"))
 ("run-all puts the groups' results first"
  "tests/harness/harness.lisp"
  "(append own (run-groups groups))"
  "(append (run-groups groups) own)"
  ("self-test: run-all: self-tests first, then the groups, under the seed"))
 ("run-all runs the groups even when a self-test failed"
  "tests/harness/harness.lisp"
  "(results (if trusted"
  "(results (if t"
  ("self-test: run-all: no group runs when a self-test fails"))
 ("run-all-or-fail never signals"
  "tests/harness/harness.lisp"
  "(unless (all-passed-p results)"
  "(unless t"
  ("self-test: run-all-or-fail: true on a pass, an error otherwise")
  :verdict-broken)
 ("tests-failed reports itself in other words"
  "tests/harness/harness.lisp"
  "~D of ~D check~:P did not pass."
  "~D of ~D failed."
  ("self-test: run-all-or-fail: true on a pass, an error otherwise"))

 ;;; The check of the table of exported symbols.
 ("external-symbols returns internal symbols too"
  "tests/harness/exports.lisp"
  "(do-external-symbols (symbol package)"
  "(do-symbols (symbol package)"
  ("self-test: external-symbols: sorted by name, internal ones left out"))
 ("mentions-p does not look into the first item of a list"
  "tests/harness/exports.lisp"
  "(or (mentions-p symbol (car tree))"
  "(or nil"
  ("self-test: mentions-p: walks conses and nothing else"))
 ("export-problems complains of exports that have an entry"
  "tests/harness/exports.lisp"
  "(unless (assoc symbol table)"
  "(when (assoc symbol table)"
  ("self-test: export-problems: nothing when every export has a test that mentions it"
   "self-test: export-problems: an export with no entry"))
 ("export-problems lets an export without an entry through"
  "tests/harness/exports.lisp"
  "(unless (assoc symbol table)"
  "(unless t"
  ("self-test: export-problems: an export with no entry"))
 ("export-problems lets an entry for an internal symbol through"
  "tests/harness/exports.lisp"
  "(unless (member symbol exported)"
  "(unless t"
  ("self-test: export-problems: an entry for a symbol that is not exported"))
 ("export-problems lets an entry with no test through"
  "tests/harness/exports.lisp"
  "(unless (rest entry)"
  "(unless t"
  ("self-test: export-problems: an entry that names no test"))
 ("export-problems does not say that a named test is missing"
  "tests/harness/exports.lisp"
  "(cond ((null test)"
  "(cond ((not t)"
  ("self-test: export-problems: an entry that names a test that does not exist"))
 ("export-problems lets a test that never mentions the symbol through"
  "tests/harness/exports.lisp"
  "((not (mentions-p symbol (third test)))"
  "((not t)"
  ("self-test: export-problems: a test that never mentions the symbol"))
 ("export-problems knows of no group unless it is given some"
  "tests/harness/exports.lisp"
  "(packages table &key (groups *groups*)"
  "(packages table &key (groups '())"
  ("self-test: export-problems: the registries default to the real ones")))

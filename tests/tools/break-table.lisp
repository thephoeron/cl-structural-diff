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
  "(reason :initarg :reason :initform nil :reader diff-fallback-reason"
  "(reason :initarg :reason :initform :unknown :reader diff-fallback-reason"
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
  "(:export #:level-equal-p"
  "(:export #:stray #:level-equal-p"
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
  "\"CL-STRUCTURAL-DIFF/MATCHING\""
  "\"CL-STRUCTURAL-DIFF/MATCHING\" \"CL-STRUCTURAL-DIFF/NO-SUCH-LAYER\""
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
  :version \"0.1.0\""
  "with no dependencies.\"
  :version \"0.1\""
  ("system: the library's version follows Semantic Versioning"
   "system: the test system has the library's version"))
 ("the test system's version drifts from the library's"
  "cl-structural-diff.asd"
  "and no dependencies.\"
  :version \"0.1.0\""
  "and no dependencies.\"
  :version \"0.0.8\""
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
  ("self-test: export-problems: the registries default to the real ones"))
 ;;; The conditions of the tree model.
 ("structural-diff-type-error is no longer a type-error"
  "src/conditions.lisp"
  "(define-condition structural-diff-type-error (structural-diff-error type-error)"
  "(define-condition structural-diff-type-error (structural-diff-error)"
  ("conditions: structural-diff-type-error is the library's error and a type-error"
   "source-changes: source-changes checks its arguments"))
 ("structural-diff-type-error leaves the library's errors"
  "src/conditions.lisp"
  "(define-condition structural-diff-type-error (structural-diff-error type-error)"
  "(define-condition structural-diff-type-error (type-error)"
  ("conditions: structural-diff-type-error is the library's error and a type-error"))
 ("the tests ask structural-diff-type-error for the wrong datum"
  "tests/conditions.lisp"
  ":datum \"seven\" :expected-type 'symbol"
  ":datum \"eight\" :expected-type 'symbol"
  ("conditions: structural-diff-type-error carries the datum and the type expected"))
 ("circular-structure-error leaves the library's errors"
  "src/conditions.lisp"
  "(define-condition circular-structure-error (structural-diff-error)"
  "(define-condition circular-structure-error (error)"
  ("conditions: circular-structure-error is an error under the root"
   "in-memory: the error for a circular structure is the library's and carries the object"))
 ("the object of circular-structure-error gets another default"
  "src/conditions.lisp"
  "(object :initarg :object :initform nil :reader circular-structure-error-object"
  "(object :initarg :object :initform :none :reader circular-structure-error-object"
  ("conditions: circular-structure-error carries the object, which defaults to NIL"))
 ("the object of circular-structure-error is filled from another argument"
  "src/conditions.lisp"
  "(object :initarg :object :initform nil :reader circular-structure-error-object"
  "(object :initarg :thing :initform nil :reader circular-structure-error-object"
  ("conditions: circular-structure-error carries the object, which defaults to NIL"))
 ("the report of circular-structure-error changes its words"
  "src/conditions.lisp"
  "\"The object contains itself, and"
  "\"The object holds itself, and"
  ("conditions: circular-structure-error reports without printing the object"))
 ("a layer of the core uses a front end"
  "src/package.lisp"
  "such as conses, vectors, strings and atoms, and objects back from trees.\")"
  "such as conses, vectors, strings and atoms, and objects back from trees.\")
(use-package '#:cl-structural-diff/in-memory '#:cl-structural-diff/edits)"
  ("packages: no package of the core uses a front end"))

 ;;; The node protocol.
 ("make-node drops the label"
  "src/nodes.lisp"
  "(make-instance 'node :kind kind :label label :label-test label-test"
  "(make-instance 'node :kind kind :label nil :label-test label-test"
  ("nodes: a node keeps what it is made with"
   "nodes: node-equal: two strings are compared with STRING=, other labels with EQL"
   "in-memory: the children of a proper list are its elements, in order"))
 ("make-node drops the label test"
  "src/nodes.lisp"
  "(make-instance 'node :kind kind :label label :label-test label-test"
  "(make-instance 'node :kind kind :label label :label-test nil"
  ("nodes: a node keeps what it is made with"
   "nodes: node-equal: the label test of the first node is used, or else of the second"
   "in-memory: an object of no known sort is a leaf compared with EQL unless a test is given"))
 ("make-node keeps the trivia as the source range"
  "src/nodes.lisp"
  ":source-range source-range"
  ":source-range trivia"
  ("nodes: a node keeps what it is made with"))
 ("a node made with no label gets one"
  "src/nodes.lisp"
  "(defun make-node (kind &key label label-test children source-range trivia)"
  "(defun make-node (kind &key (label 0) label-test children source-range trivia)"
  ("nodes: a node made from a kind alone has no label, test, children, range or trivia"
   "in-memory: NIL is a list with no children and no label"))
 ("a node does not count itself in its size"
  "src/nodes.lisp"
  "(size 1)"
  "(size 0)"
  ("nodes: a node made from a kind alone has no label, test, children, range or trivia"
   "nodes: node-size counts the node and everything under it"
   "nodes: a node with a great many children is made and compared"
   "in-memory: NIL is a list with no children and no label"
   "in-memory: shared structure is not circular: a shared part is in the tree each time"
   "in-memory: a list of a great many elements is made into a tree and compared"
   "in-memory: trials: the size of a tree is the size the generators count"))
 ("a node counts each child as one node"
  "src/nodes.lisp"
  "(incf size (node-size child))"
  "(incf size 1)"
  ("nodes: node-size counts the node and everything under it"
   "in-memory: trials: the size of a tree is the size the generators count"))
 ("make-node keeps the vector of children it is given"
  "src/nodes.lisp"
  "(children (make-array (length children) :initial-contents children))"
  "(children (if (vectorp children) children (make-array (length children) :initial-contents children)))"
  ("nodes: a node copies the children it is given"))
 ("the children of a node are kept in a vector that is not simple"
  "src/nodes.lisp"
  "(children (make-array (length children) :initial-contents children))"
  "(children (make-array (length children) :adjustable t :initial-contents children))"
  ("nodes: children are taken from a list or a vector and kept as a simple vector"))
 ("make-node takes a kind that is not a symbol"
  "src/nodes.lisp"
  "(unless (symbolp kind)"
  "(unless t"
  ("nodes: make-node refuses a kind that is not a symbol"))
 ("make-node refuses a kind with a plain type-error"
  "src/nodes.lisp"
  "(error 'structural-diff-type-error :datum kind :expected-type 'symbol)"
  "(error 'type-error :datum kind :expected-type 'symbol)"
  ("nodes: make-node refuses a kind that is not a symbol"))
 ("the error for a kind names another type"
  "src/nodes.lisp"
  ":datum kind :expected-type 'symbol"
  ":datum kind :expected-type 'keyword"
  ("nodes: make-node refuses a kind that is not a symbol"))
 ("make-node takes a child that is not a node"
  "src/nodes.lisp"
  "(unless (typep child 'node)"
  "(unless t"
  ("nodes: make-node refuses a child that is not a node"))
 ("the error for a child carries the children and not the child"
  "src/nodes.lisp"
  ":datum child :expected-type 'node"
  ":datum children :expected-type 'node"
  ("nodes: make-node refuses a child that is not a node"))
 ("a function of the protocol is made an ordinary function"
  "src/nodes.lisp"
  "a node never changes once it is made.\"))"
  "a node never changes once it is made.\"))
(fmakunbound 'node-size)
(defun node-size (node) (slot-value node 'size))"
  ("nodes: the protocol is generic functions, so another class can answer it"))

 ;;; Hashing.
 ("a step of the hash uses another multiplier"
  "src/nodes.lisp"
  "#xBF58476D1CE4E5B9)))"
  "#xBF58476D1CE4E5B7)))"
  ("nodes: mix: known answers of SplitMix64"
   "nodes: node-hash: the same answers on every implementation"
   "in-memory: node-from-object: the same hashes on every implementation"))
 ("a step of the hash does not add 1 to the word"
  "src/nodes.lisp"
  "(+ (* hash #x9E3779B97F4A7C15) word 1)"
  "(+ (* hash #x9E3779B97F4A7C15) word)"
  ("nodes: mix: known answers of SplitMix64"
   "nodes: node-hash: the same answers on every implementation"))
 ("the hash does not stay within 64 bits"
  "src/nodes.lisp"
  "(logxor z (ash z -31))))"
  "(logxor z (ash z 31))))"
  ("nodes: mix: known answers of SplitMix64"
   "nodes: the hash is an integer from 0 to 2^64 - 1"))
 ("the hash leaves out the kind"
  "src/nodes.lisp"
  "(mix-label (mix-symbol 0 kind) label))"
  "(mix-label 0 label))"
  ("nodes: the hash depends on the kind: its name and its package"
   "nodes: node-hash: the same answers on every implementation"
   "in-memory: the hash tells apart objects that look alike"))
 ("the hash of a symbol leaves out its package"
  "src/nodes.lisp"
  "(mix-string (mix hash 1) (package-name package))"
  "(mix hash 1)"
  ("nodes: the hash depends on the kind: its name and its package"
   "nodes: the hash depends on the label: strings, characters, symbols and numbers by content"))
 ("the hash of a symbol leaves out its name"
  "src/nodes.lisp"
  "(symbol-name symbol))))"
  "\"\")))"
  ("nodes: the hash depends on the kind: its name and its package"
   "nodes: a symbol with no package counts by its name"))
 ("a symbol with no package is hashed as a keyword"
  "src/nodes.lisp"
  "(package-name package))
                    (mix hash 0))"
  "(package-name package))
                    (mix-string (mix hash 1) \"KEYWORD\"))"
  ("nodes: a symbol with no package counts by its name"))
 ("the hash of a string counts its code points and leaves them out"
  "src/nodes.lisp"
  "(setf hash (mix hash code)"
  "(setf hash (mix hash 0)"
  ("nodes: the hash depends on the label: strings, characters, symbols and numbers by content"
   "nodes: node-hash: the same answers on every implementation"
   "nodes: node-hash: strings with characters above U+FFFF have the same answers on every implementation"
   "nodes: mix-string: the number of code points, and then each code point"))
 ("the hash of a string takes in the room of the string"
  "src/nodes.lisp"
  "(let ((end (length string))"
  "(let ((end (array-total-size string))"
  ("nodes: labels that are the same have the same hash"))
 ("the hash of a string counts its characters and not its code points"
  "src/nodes.lisp"
  "(setf hash (mix hash count))"
  "(setf hash (mix hash end))"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("a high surrogate and a low one stay two code points"
  "src/nodes.lisp"
  "(if (<= #xDC00 next #xDFFF)"
  "(if (<= #xDC00 next -1)"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the high surrogates start one code late"
  "src/nodes.lisp"
  "(<= #xD800 code #xDBFF)"
  "(<= #xD801 code #xDBFF)"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the high surrogates end one code early"
  "src/nodes.lisp"
  "(<= #xD800 code #xDBFF)"
  "(<= #xD800 code #xDBFE)"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the high surrogates start one code early"
  "src/nodes.lisp"
  "(<= #xD800 code #xDBFF)"
  "(<= #xD7FF code #xDBFF)"
  ("nodes: mix-string: a surrogate with no partner is its own code"))
 ("the high surrogates end one code late"
  "src/nodes.lisp"
  "(<= #xD800 code #xDBFF)"
  "(<= #xD800 code #xDC00)"
  ("nodes: mix-string: a surrogate with no partner is its own code"))
 ("the low surrogates start one code late"
  "src/nodes.lisp"
  "(<= #xDC00 next #xDFFF)"
  "(<= #xDC01 next #xDFFF)"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the low surrogates end one code early"
  "src/nodes.lisp"
  "(<= #xDC00 next #xDFFF)"
  "(<= #xDC00 next #xDFFE)"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the low surrogates start one code early"
  "src/nodes.lisp"
  "(<= #xDC00 next #xDFFF)"
  "(<= #xDBFF next #xDFFF)"
  ("nodes: mix-string: a surrogate with no partner is its own code"))
 ("the low surrogates end one code late"
  "src/nodes.lisp"
  "(<= #xDC00 next #xDFFF)"
  "(<= #xDC00 next #xE000)"
  ("nodes: mix-string: a surrogate with no partner is its own code"))
 ("the code point of two surrogates starts at 0 and not at #x10000"
  "src/nodes.lisp"
  "(values (+ #x10000 (ash"
  "(values (+ (ash"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the high surrogate of a pair is shifted by 11 bits"
  "src/nodes.lisp"
  "(ash (- code #xD800) 10)"
  "(ash (- code #xD800) 11)"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("the low surrogate of a pair is counted again as a code point"
  "src/nodes.lisp"
  "(+ index 2))"
  "(+ index 1))"
  ("nodes: mix-string: a high surrogate and the low surrogate after it are one code point"))
 ("a high surrogate at the end of a string looks past the end"
  "src/nodes.lisp"
  "(and (<= #xD800 code #xDBFF) (< (1+ index) end))"
  "(and (<= #xD800 code #xDBFF) (<= (1+ index) end))"
  ("nodes: mix-string: a surrogate with no partner is its own code"))
 ("code-units gives two surrogates for the last code a character can have"
  "tests/support.lisp"
  "(if (< code-point limit)"
  "(if (< (1+ code-point) limit)"
  ("nodes: code-units: the code point where characters reach it, and two surrogates where they stop short"))
 ("code-units shifts the high surrogate by 11 bits"
  "tests/support.lisp"
  "(+ #xD800 (ash offset -10))"
  "(+ #xD800 (ash offset -11))"
  ("nodes: code-units: the code point where characters reach it, and two surrogates where they stop short"))
 ("code-units keeps 9 bits for the low surrogate"
  "tests/support.lisp"
  "(logand offset #x3FF)"
  "(logand offset #x1FF)"
  ("nodes: code-units: the code point where characters reach it, and two surrogates where they stop short"))
 ("string-of-codes asks for a character one code past the last"
  "tests/support.lisp"
  "(and (< code char-code-limit) (code-char code))"
  "(and (<= code char-code-limit) (code-char code))"
  ("nodes: string-of-codes: a string where every code has a character, and NIL where one has none"))
 ("string-of-codes makes a string when one code has a character"
  "tests/support.lisp"
  "(and (every #'characterp characters)"
  "(and (some #'characterp characters)"
  ("nodes: string-of-codes: a string where every code has a character, and NIL where one has none"))
 ("the hash of an integer leaves out its sign"
  "src/nodes.lisp"
  "(mix (mix hash (1+ (signum integer))) words)"
  "(mix (mix hash 1) words)"
  ("nodes: the hash depends on the label: strings, characters, symbols and numbers by content"))
 ("the hash of an integer takes half of each word"
  "src/nodes.lisp"
  "(ldb (byte 64 (* 64 index)) magnitude)"
  "(ldb (byte 32 (* 64 index)) magnitude)"
  ("nodes: node-hash: the same answers on every implementation"))
 ("the hash of a float leaves out its format"
  "src/nodes.lisp"
  "(mix (mix hash (1+ sign)) (float-digits float))"
  "(mix (mix hash (1+ sign)) 0)"
  ("nodes: the hash depends on the label: strings, characters, symbols and numbers by content"
   "in-memory: the hash tells apart objects that look alike"))
 ("the hash of a float leaves out its sign"
  "src/nodes.lisp"
  "(mix (mix hash (1+ sign)) (float-digits float))"
  "(mix (mix hash 1) (float-digits float))"
  ("nodes: the hash depends on the label: strings, characters, symbols and numbers by content"))
 ("the hash of a float leaves the factors of two in"
  "src/nodes.lisp"
  "(let ((shift (max 0 (1- (integer-length (logand significand (- significand)))))))"
  "(let ((shift 0))"
  ("nodes: node-hash: the same answers on every implementation"))
 ("the hash of a ratio leaves out its denominator"
  "src/nodes.lisp"
  "(denominator number)"
  "1"
  ("nodes: the hash depends on the label: strings, characters, symbols and numbers by content"))
 ("the hash of a complex number leaves out its imaginary part"
  "src/nodes.lisp"
  "(imagpart number)"
  "0"
  ("nodes: node-hash: the same answers on every implementation"))
 ("a label that is compared by identity is hashed with SXHASH"
  "src/nodes.lisp"
  "(t (mix hash 0))))"
  "(t (mix hash (sxhash label)))))"
  ("nodes: a label that is compared by identity is left out of the hash"))
 ("a label under a label test is hashed"
  "src/nodes.lisp"
  "(hash (mix (if label-test"
  "(hash (mix (if nil"
  ("nodes: a label under a label test is left out of the hash"))
 ("the hash leaves out the number of children"
  "src/nodes.lisp"
  "(mix-label (mix-symbol 0 kind) label))
                    (length children))))"
  "(mix-label (mix-symbol 0 kind) label))
                    0)))"
  ("nodes: node-hash: the same answers on every implementation"))
 ("the hash leaves out the children"
  "src/nodes.lisp"
  "(setf hash (mix hash (node-hash child)))"
  "(setf hash (mix hash 0))"
  ("nodes: the hash depends on the children: which, how many, in what order, how nested"
   "in-memory: the hash tells apart objects that look alike"
   "in-memory: trials: node-equal and the hash agree with the generators on edited trees"))
 ("the hash takes the children in no order"
  "src/nodes.lisp"
  "(setf hash (mix hash (node-hash child)))"
  "(setf hash (ldb (byte 64 0) (+ hash (node-hash child))))"
  ("nodes: the hash depends on the children: which, how many, in what order, how nested"))
 ("the hash takes in the source range"
  "src/nodes.lisp"
  "(mix-label (mix-symbol 0 kind) label))"
  "(mix-label (mix-symbol (if source-range 1 0) kind) label))"
  ("nodes: the source range and the trivia are left out of the hash and of node-equal"))

 ;;; Equality.
 ("node-equal is true of any two nodes"
  "src/nodes.lisp"
  "(or (eq a b)"
  "(or t"
  ("nodes: node-equal: the kind, the label, the number of children and each child count"
   "in-memory: a vector and a list of the same elements are different trees"
   "in-memory: objects that differ in one place give trees that are not node-equal"
   "in-memory: the test is for objects of no known sort only"
   "in-memory: opened objects are the same when their classes and their parts are"))
 ("node-equal does not start from identity"
  "src/nodes.lisp"
  "(or (eq a b)"
  "(or nil"
  ("nodes: node-equal: a node equals itself and a tree made the same way"))
 ("node-equal is true of a node and itself only"
  "src/nodes.lisp"
  "(and (= (node-hash a) (node-hash b))"
  "(and nil"
  ("nodes: the source range and the trivia are left out of the hash and of node-equal"
   "nodes: node-equal: a node equals itself and a tree made the same way"
   "nodes: a node with a great many children is made and compared"
   "in-memory: objects that are the same give trees that are node-equal and have one hash"
   "in-memory: a list of a great many elements is made into a tree and compared"))
 ("node-equal takes the hash's word for the kind"
  "src/nodes.lisp"
  "(eq (node-kind a) (node-kind b))"
  "t"
  ("nodes: node-equal: nodes with the same hash are still compared part by part"))
 ("node-equal takes the hash's word for the number of children"
  "src/nodes.lisp"
  "(= (length (node-children a)) (length (node-children b)))"
  "t"
  ("nodes: node-equal: nodes with the same hash are still compared part by part"))
 ("node-equal takes the hash's word for the children"
  "src/nodes.lisp"
  "(every #'node-equal (node-children a) (node-children b))"
  "t"
  ("nodes: node-equal: nodes with the same hash are still compared part by part"))
 ("node-equal compares the first label with itself"
  "src/nodes.lisp"
  "(node-label a) (node-label b))"
  "(node-label a) (node-label a))"
  ("nodes: node-equal: two strings are compared with STRING=, other labels with EQL"
   "nodes: node-equal: the label test of the first node is used, or else of the second"
   "nodes: node-equal: nodes with the same hash are still compared part by part"))
 ("node-equal compares every label with EQL"
  "src/nodes.lisp"
  "(or (node-label-test a) (node-label-test b) #'label-equal)"
  "(or (node-label-test a) (node-label-test b) #'eql)"
  ("nodes: node-equal: two strings are compared with STRING=, other labels with EQL"
   "in-memory: a string is a leaf whose label is a copy of it"
   "in-memory: objects that are the same give trees that are node-equal and have one hash"
   "in-memory: trials: a tree made twice from one seed is node-equal with one hash"))
 ("node-equal asks the second node for its label test first"
  "src/nodes.lisp"
  "(or (node-label-test a) (node-label-test b) #'label-equal)"
  "(or (node-label-test b) (node-label-test a) #'label-equal)"
  ("nodes: node-equal: the label test of the first node is used, or else of the second"))
 ("node-equal never asks the second node for its label test"
  "src/nodes.lisp"
  "(or (node-label-test a) (node-label-test b) #'label-equal)"
  "(or (node-label-test a) #'label-equal)"
  ("nodes: node-equal: the label test of the first node is used, or else of the second"))
 ("a string is the same label as any other string"
  "src/nodes.lisp"
  "(and (stringp b) (string= a b))"
  "(stringp b)"
  ("nodes: node-equal: nodes with the same hash are still compared part by part"
   "merge-source: the same change on both sides is made once, and so is the same delete"))
 ("two strings are the same label whatever their case"
  "src/nodes.lisp"
  "(and (stringp b) (string= a b))"
  "(and (stringp b) (string-equal a b))"
  ("nodes: node-equal: nodes with the same hash are still compared part by part"))

 ;;; The in-memory front end.
 ("NIL is made a symbol"
  "src/in-memory.lisp"
  "(null (make-node :list))"
  "(null (make-node :symbol :label object))"
  ("in-memory: each sort of object gives its kind of node"
   "in-memory: NIL is a list with no children and no label"))
 ("a dotted list is made a list"
  "src/in-memory.lisp"
  "(setf kind :dotted-list))"
  "(setf kind :list))"
  ("in-memory: each sort of object gives its kind of node"
   "in-memory: the children of a dotted list are its elements and then its tail"
   "in-memory: objects that differ in one place give trees that are not node-equal"
   "in-memory: the hash tells apart objects that look alike"))
 ("the tail of a dotted list is left out"
  "src/in-memory.lisp"
  "(push (from rest) children)"
  "nil"
  ("in-memory: the children of a dotted list are its elements and then its tail"
   "in-memory: trials: the size of a tree is the size the generators count"))
 ("the children of a list come out in reverse"
  "src/in-memory.lisp"
  "(make-node kind :children (nreverse children))"
  "(make-node kind :children children)"
  ("in-memory: the children of a proper list are its elements, in order"
   "in-memory: the children of a dotted list are its elements and then its tail"))
 ("a vector is made a list"
  "src/in-memory.lisp"
  "(make-node :vector :children children)"
  "(make-node :list :children children)"
  ("in-memory: each sort of object gives its kind of node"
   "in-memory: a vector and a list of the same elements are different trees"
   "in-memory: the hash tells apart objects that look alike"))
 ("the elements of a vector past its fill pointer are counted"
  "src/in-memory.lisp"
  "(let ((children (map 'list #'from vector)))"
  "(let ((children (loop for index below (array-total-size vector) collect (from (aref vector index)))))"
  ("in-memory: the children of a vector are its elements, up to its fill pointer"))
 ("a string is made a vector of characters"
  "src/in-memory.lisp"
  "(string (make-node :string :label (copy-seq object)))"
  "(bit-vector (make-node :string :label (copy-seq object)))"
  ("in-memory: each sort of object gives its kind of node"
   "in-memory: the children of a vector are its elements, up to its fill pointer"
   "in-memory: a string is a leaf whose label is a copy of it"))
 ("the label of a string is the string itself"
  "src/in-memory.lisp"
  "(make-node :string :label (copy-seq object))"
  "(make-node :string :label object)"
  ("in-memory: a string is a leaf whose label is a copy of it"))
 ("a symbol is labelled with its name"
  "src/in-memory.lisp"
  "(symbol (make-node :symbol :label object))"
  "(symbol (make-node :symbol :label (symbol-name object)))"
  ("in-memory: the children of a proper list are its elements, in order"
   "in-memory: symbols, numbers and characters are leaves labelled with themselves"))
 ("a character is made a number"
  "src/in-memory.lisp"
  "(character (make-node :character :label object))"
  "(character (make-node :number :label (char-code object)))"
  ("in-memory: each sort of object gives its kind of node"
   "in-memory: symbols, numbers and characters are leaves labelled with themselves"))
 ("the default method of object-parts opens every object"
  "src/in-memory.lisp"
  "(values '() nil)))"
  "(values '() t)))"
  ("in-memory: each sort of object gives its kind of node"
   "in-memory: an object of no known sort is a leaf compared with EQL unless a test is given"
   "in-memory: an object is a leaf unless a method of object-parts opens it"))
 ("an opened object is labelled with itself"
  "src/in-memory.lisp"
  ":label (class-name (class-of object))"
  ":label object"
  ("in-memory: object-parts opens up a class: an instance becomes a node of its parts"
   "in-memory: opened objects are the same when their classes and their parts are"))
 ("an opened object has no label"
  "src/in-memory.lisp"
  ":label (class-name (class-of object))"
  ":label nil"
  ("in-memory: object-parts opens up a class: an instance becomes a node of its parts"
   "in-memory: opened objects are the same when their classes and their parts are"))
 ("the parts of an opened object are left out"
  "src/in-memory.lisp"
  "(let ((children (map 'list #'from parts)))"
  "(let ((children (map 'list #'from '())))"
  ("in-memory: object-parts opens up a class: an instance becomes a node of its parts"
   "in-memory: opened objects are the same when their classes and their parts are"))
 ("the test is not passed on to the leaves"
  "src/in-memory.lisp"
  "(make-node :object :label object :label-test test)"
  "(make-node :object :label object :label-test #'eql)"
  ("in-memory: an object of no known sort is a leaf compared with EQL unless a test is given"
   "in-memory: the test is for objects of no known sort only"))
 ("the test is used for strings too"
  "src/in-memory.lisp"
  "(make-node :string :label (copy-seq object))"
  "(make-node :string :label (copy-seq object) :label-test test)"
  ("in-memory: a string is a leaf whose label is a copy of it"
   "in-memory: the test is for objects of no known sort only"))
 ("a circular structure is refused with another error"
  "src/in-memory.lisp"
  "(error 'circular-structure-error :object object))"
  "(error 'structural-diff-error))"
  ("in-memory: a circular structure is refused, whichever way it comes back to itself"))
 ("the error for a circular structure does not carry the object"
  "src/in-memory.lisp"
  "(error 'circular-structure-error :object object))"
  "(error 'circular-structure-error))"
  ("in-memory: the error for a circular structure is the library's and carries the object"))
 ("a vector that holds itself is refused with another error"
  "src/in-memory.lisp"
  "(enter vector)"
  "(progn (when (gethash vector inside) (error 'structural-diff-error)) (setf (gethash vector inside) t))"
  ("in-memory: a circular structure is refused, whichever way it comes back to itself"))
 ("an opened object that holds itself is refused with another error"
  "src/in-memory.lisp"
  "(enter object)"
  "(progn (when (gethash object inside) (error 'structural-diff-error)) (setf (gethash object inside) t))"
  ("in-memory: a circular structure is refused, whichever way it comes back to itself"))
 ("a list is never left, so shared structure is taken for circular"
  "src/in-memory.lisp"
  "(leave list)"
  "(progn)"
  ("in-memory: shared structure is not circular: a shared part is in the tree each time"))
 ("a list that holds itself is refused with another error"
  "src/in-memory.lisp"
  "(enter list)"
  "(progn (when (gethash list inside) (error 'structural-diff-error)) (setf (gethash list inside) t))"
  ("in-memory: a circular structure is refused, whichever way it comes back to itself"))
 ("a list whose tail comes round is refused with another error"
  "src/in-memory.lisp"
  "(error 'circular-structure-error
                                        :object (cycle-start list steps)))"
  "(error 'structural-diff-error))"
  ("in-memory: a circular structure is refused, whichever way it comes back to itself"))
 ("a list whose tail comes round is refused at the cons the walk happened to mark"
  "src/in-memory.lisp"
  ":object (cycle-start list steps)))"
  ":object rest))"
  ("in-memory: the error for a circular structure is the library's and carries the object"))
 ("a list whose tail comes round is always refused at its first cons"
  "src/in-memory.lisp"
  "(loop until (eq list ahead)"
  "(loop until t"
  ("in-memory: the error for a circular structure is the library's and carries the object"))
 ("the mark is put one cons ahead of the walk, so a plain list is taken for circular"
  "src/in-memory.lisp"
  "(setf mark rest"
  "(setf mark (cdr rest)"
  ("in-memory: each sort of object gives its kind of node"))
 ("a vector is never left, so a shared vector is taken for circular"
  "src/in-memory.lisp"
  "(leave vector)"
  "(progn)"
  ("in-memory: shared structure is not circular: a shared part is in the tree each time"))
 ("an opened object is never left, so a shared one is taken for circular"
  "src/in-memory.lisp"
  "(leave object)"
  "(progn)"
  ("in-memory: shared structure is not circular: a shared part is in the tree each time"))

 ;;; The generators.
 ("the pool loses an atom"
  "tests/generators/trees.lisp"
  ":a :b :c 'car 'quote 'lambda 't)"
  ":a :b :c 'car 'quote 'lambda)"
  ("tree-generators: the pool is 26 atoms of every sort, with NIL first"))
 ("random-atom never draws the last atom of the pool"
  "tests/generators/trees.lisp"
  "(aref *atoms* (rng-below rng (length *atoms*)))"
  "(aref *atoms* (rng-below rng (1- (length *atoms*))))"
  ("tree-generators: random-atom: every atom of the pool is drawn"))
 ("random-tree gives a list one node too many"
  "tests/generators/trees.lisp"
  "((< shape 6)
           (random-children rng (1- size)))"
  "((< shape 6)
           (random-children rng size))"
  ("tree-generators: random-tree: the same answers on every implementation"
   "tree-generators: trials: a random tree is never larger than the size asked for"))
 ("random-tree makes more than an atom at size 1"
  "tests/generators/trees.lisp"
  "(cond ((or (< size 2) (< shape 2))"
  "(cond ((or (< size 1) (< shape 2))"
  ("tree-generators: random-tree: a size below 2 gives an atom"))
 ("random-tree makes no vectors"
  "tests/generators/trees.lisp"
  "((< shape 7)"
  "((< shape 6)"
  ("tree-generators: random-tree: the same answers on every implementation"
   "tree-generators: random-tree: every shape is made, the empty ones too"))
 ("tree-children leaves out the tail of a dotted list"
  "tests/generators/trees.lisp"
  "finally (return (append elements (list cell)))"
  "finally (return elements)"
  ("tree-generators: tree-children: the elements of a list or vector, the tail of a dotted list last"
   "tree-generators: tree-size: the tree itself and everything in it"
   "tree-generators: tree-paths: the root first, then every node in reading order"
   "in-memory: trials: the size of a tree is the size the generators count"))
 ("tree-children gives the list itself"
  "tests/generators/trees.lisp"
  "(:list (copy-list tree))"
  "(:list tree)"
  ("tree-generators: tree-children: the elements of a list or vector, the tail of a dotted list last"
   "tree-generators: edited-tree: the tree it is given is left as it was"))
 ("tree-size counts the tree itself twice"
  "tests/generators/trees.lisp"
  "(1+ (reduce #'+ (mapcar #'tree-size (tree-children tree))))"
  "(+ 2 (reduce #'+ (mapcar #'tree-size (tree-children tree))))"
  ("tree-generators: tree-size: the tree itself and everything in it"
   "tree-generators: trials: a tree has one path for each of its nodes"))
 ("tree-paths puts the root last"
  "tests/generators/trees.lisp"
  "(cons '()
        (loop for child in (tree-children tree)
              for index from 0
              append (mapcar (lambda (path) (cons index path))
                             (tree-paths child))))"
  "(append
        (loop for child in (tree-children tree)
              for index from 0
              append (mapcar (lambda (path) (cons index path))
                             (tree-paths child)))
        (list '()))"
  ("tree-generators: tree-paths: the root first, then every node in reading order"))
 ("tree-paths leaves out the last child"
  "tests/generators/trees.lisp"
  "(loop for child in (tree-children tree)
              for index from 0"
  "(loop for child in (butlast (tree-children tree))
              for index from 0"
  ("tree-generators: tree-paths: the root first, then every node in reading order"
   "tree-generators: trials: a tree has one path for each of its nodes"))
 ("tree-ref counts children from 1"
  "tests/generators/trees.lisp"
  "(setf tree (nth index (tree-children tree)))"
  "(setf tree (nth (1+ index) (tree-children tree)))"
  ("tree-generators: tree-ref: the node a path leads to"))
 ("same-tree-p leaves out the shape"
  "tests/generators/trees.lisp"
  "(and (eq shape (tree-shape b))"
  "(and t"
  ("tree-generators: same-tree-p: the shape, the children one by one, and the leaves"))
 ("same-tree-p leaves out the children"
  "tests/generators/trees.lisp"
  "(every #'same-tree-p children-a children-b)"
  "t"
  ("tree-generators: same-tree-p: the shape, the children one by one, and the leaves"))
 ("same-tree-p compares strings by identity"
  "tests/generators/trees.lisp"
  "(and (stringp b) (string= a b))"
  "(eq a b)"
  ("tree-generators: same-tree-p: the shape, the children one by one, and the leaves"
   "tree-generators: random-tree: the same answers on every implementation"))
 ("same-tree-p compares leaves by their printed form"
  "tests/generators/trees.lisp"
  "(eql a b)))"
  "(equalp a b)))"
  ("tree-generators: same-tree-p: the shape, the children one by one, and the leaves"))
 ("a replace puts a list of the tree in"
  "tests/generators/edits.lisp"
  "(update tree path (constantly (first arguments)))"
  "(update tree path (constantly (list (first arguments))))"
  ("tree-generators: edited-tree: replace puts a tree in place of a node"))
 ("an insert puts the tree in twice"
  "tests/generators/edits.lisp"
  "(list (second arguments))"
  "(list (second arguments) (second arguments))"
  ("tree-generators: edited-tree: insert puts a tree among the children of a node"
   "tree-generators: edited-tree: move takes a node out and puts it in somewhere else"))
 ("an insert puts the tree one place too late"
  "tests/generators/edits.lisp"
  "(append (subseq children 0 (first arguments))
                                    (list (second arguments))
                                    (subseq children (first arguments)))"
  "(append (subseq children 0 (min (length children) (1+ (first arguments))))
                                    (list (second arguments))
                                    (subseq children (min (length children) (1+ (first arguments)))))"
  ("tree-generators: edited-tree: insert puts a tree among the children of a node"))
 ("a delete takes out the first child whatever the path"
  "tests/generators/edits.lisp"
  "(:delete
         (update-children tree parent
                          (lambda (children)
                            (append (subseq children 0 place)
                                    (subseq children (1+ place))))))"
  "(:delete
         (update-children tree parent
                          (lambda (children)
                            (append (subseq children 0 0)
                                    (subseq children 1)))))"
  ("tree-generators: edited-tree: delete takes a node out"))
 ("a move puts the node first wherever it is sent"
  "tests/generators/edits.lisp"
  "(list :insert (first arguments) (second arguments)"
  "(list :insert (first arguments) 0"
  ("tree-generators: edited-tree: move takes a node out and puts it in somewhere else"))
 ("a move leaves the node where it was too"
  "tests/generators/edits.lisp"
  "(edited-tree (edited-tree tree (list :delete path))"
  "(edited-tree (edited-tree tree (list :wrap '()))"
  ("tree-generators: edited-tree: move takes a node out and puts it in somewhere else"))
 ("a wrap wraps twice"
  "tests/generators/edits.lisp"
  "(update tree path #'list))"
  "(update tree path (lambda (node) (list (list node)))))"
  ("tree-generators: edited-tree: wrap puts a node in a list of its own"))
 ("an unwrap drops the children"
  "tests/generators/edits.lisp"
  "(tree-children (nth place children))"
  "'()"
  ("tree-generators: edited-tree: unwrap puts the children of a node in its place"))
 ("an edit of a kind that is not known does nothing"
  "tests/generators/edits.lisp"
  "(error \"~S is not an edit this generator knows.\" edit)"
  "tree"
  ("tree-generators: edited-tree: an edit of a kind it does not know is an error"))
 ("an edit changes the vector it is given"
  "tests/generators/edits.lisp"
  "(:vector (coerce children 'simple-vector))"
  "(:vector (replace tree children) (coerce children 'simple-vector))"
  ("tree-generators: edited-tree: the tree it is given is left as it was"))
 ("random-edit never unwraps"
  "tests/generators/edits.lisp"
  "(aref #(:replace :insert :delete :move :wrap :unwrap) (rng-below rng 6))"
  "(aref #(:replace :insert :delete :move :wrap :unwrap) (rng-below rng 5))"
  ("tree-generators: random-edit: the same answers on every implementation"
   "tree-generators: random-edit: every kind of edit is made"))
 ("random-edit describes another edit than the one it made"
  "tests/generators/edits.lisp"
  "(values (edited-tree tree edit) edit)"
  "(values (edited-tree tree edit) (list :wrap '()))"
  ("tree-generators: random-edit: the same answers on every implementation"
   "tree-generators: random-edit: every kind of edit is made"
   "tree-generators: trials: the description of a random edit makes the same tree again"))
 ("random-edit falls back to replacing a child, which an atom has none of"
  "tests/generators/edits.lisp"
  "(setf edit (list :replace (pick (cons '() members)) (random-tree rng size)))"
  "(setf edit (list :replace (pick members) (random-tree rng size)))"
  ("tree-generators: random-edit: a tree that is an atom is replaced or wrapped"))
 ("random-edit changes the tree it is given"
  "tests/generators/edits.lisp"
  "(values (edited-tree tree edit) edit)"
  "(values (edited-tree tree edit) (progn (when (consp tree) (setf (car tree) :changed)) edit))"
  ("tree-generators: trials: a random edit leaves the tree it is given as it was"))
 ("random-edit inserts a tree much larger than asked for"
  "tests/generators/edits.lisp"
  "(list :insert path (rng-below rng (places tree path))
                                  (random-tree rng size))"
  "(list :insert path (rng-below rng (places tree path))
                                  (random-tree rng (* 20 size)))"
  ("tree-generators: trials: a random edit brings in a tree of at most the size asked for"))
 ("random-edits gives the descriptions newest first"
  "tests/generators/edits.lisp"
  "(values tree (reverse edits))"
  "(values tree edits)"
  ("tree-generators: trials: random edits are described in order, each against the tree before it"))
 ("random-edits makes one edit too many"
  "tests/generators/edits.lisp"
  "(dotimes (index count)"
  "(dotimes (index (1+ count))"
  ("tree-generators: trials: random edits are described in order, each against the tree before it"
   "tree-generators: random-edits: no edits give the tree itself and no descriptions"))

 ;;; The conditions of matching and edit scripts.
 ("edit-error is made a type-error"
  "src/conditions.lisp"
  "(define-condition edit-error (structural-diff-error)"
  "(define-condition edit-error (structural-diff-error type-error)"
  ("conditions: edit-error is an error under the root and not a type-error"))
 ("edit-error's edit defaults to :none"
  "src/conditions.lisp"
  "((edit :initarg :edit :initform nil :reader edit-error-edit"
  "((edit :initarg :edit :initform :none :reader edit-error-edit"
  ("conditions: edit-error carries the edit and the reason, which default to NIL"))
 ("edit-error's report says less"
  "src/conditions.lisp"
  "\"An edit doesn't fit the tree or is malformed: ~(~A~).\""
  "\"An edit doesn't fit the tree: ~(~A~).\""
  ("conditions: edit-error reports the reason and not the edit"))

 ;;; The packages, again.
 ("a layer of the core takes in a symbol of a front end"
  "src/package.lisp"
  "such as conses, vectors, strings and atoms, and objects back from trees.\")"
  "such as conses, vectors, strings and atoms, and objects back from trees.\")
(import 'cl-structural-diff/in-memory:node-from-object '#:cl-structural-diff/edits)"
  ("packages: no package of the core has a symbol of a front end or an output"))

 ;;; Labels.
 ("labels are compared by EQ"
  "src/nodes.lisp"
  "(and (stringp b) (string= a b))"
  "(eq a b)"
  ("matching: strings are paired by STRING=, so equal strings are not edits"))

 ;;; Objects back from trees.
 ("object-from-node puts the last element of a dotted list in twice"
  "src/in-memory.lisp"
  "(dolist (part (rest (reverse parts)) result)"
  "(dolist (part (reverse parts) result)"
  ("objects-from-trees: object-from-node gives back each sort of object"
   "objects-from-trees: trials: object-from-node undoes node-from-object"))
 ("object-from-node makes an adjustable vector"
  "src/in-memory.lisp"
  "(:vector (make-array (length parts) :initial-contents parts))"
  "(:vector (make-array (length parts) :initial-contents parts :adjustable t))"
  ("objects-from-trees: a vector comes back as a simple vector of its elements"))
 ("object-from-node gives back the label of a string node"
  "src/in-memory.lisp"
  "(:string (copy-seq label))"
  "(:string label)"
  ("objects-from-trees: the object is made new, and a string is a copy"))
 ("object-from-node does not know a leaf of kind :object"
  "src/in-memory.lisp"
  "((:symbol :number :character :object) label)"
  "((:symbol :number :character) label)"
  ("objects-from-trees: a leaf of kind :object comes back as the object itself"))
 ("object-from-node hands the parts of an instance over backwards"
  "src/in-memory.lisp"
  "(funcall make-instance label parts)"
  "(funcall make-instance label (reverse parts))"
  ("objects-from-trees: an instance is made by the function given, from its class name and parts"))
 ("object-from-node names the class, not the kind, of an instance it can't make"
  "src/in-memory.lisp"
  "(error 'structural-diff-type-error :datum kind"
  "(error 'structural-diff-type-error :datum label"
  ("objects-from-trees: an instance with no function to make it is a type error"))
 ("object-from-node signals an error that is not a type error on a kind it does not make"
  "src/in-memory.lisp"
  "(t (error 'structural-diff-type-error"
  "(t (error 'structural-diff-error"
  ("objects-from-trees: a node of a kind the front end does not make is a type error"))

 ;;; Matching.
 ("identical subtrees are not looked for"
  "src/matching.lisp"
  "    (dolist (occ targets)"
  "    (dolist (occ '())"
  ("matching: a subtree smaller than MIN-SIZE is not matched across the tree"))
 ("an identical subtree at the same path is not preferred"
  "src/matching.lisp"
  "(find (occ-path occ) candidates :key #'occ-path :test #'equal)"
  "nil"
  ("matching: of equal subtrees of the base, the one at the same path is taken first"))
 ("an identical subtree under the partner of the parent is not preferred"
  "src/matching.lisp"
  "(and home (find home candidates :key #'occ-parent))"
  "nil"
  ("matching: then a child of the partner of the parent"))
 ("identical subtrees are taken last first"
  "src/matching.lisp"
  "(reverse (gethash (node-hash node) by-hash))"
  "(gethash (node-hash node) by-hash)"
  ("matching: then the first a reader meets"))
 ("identical subtrees are matched in the order a reader meets them, not largest first"
  "src/matching.lisp"
  "(setf targets (stable-sort (nreverse targets) #'> :key #'occ-size))"
  "(setf targets (nreverse targets))"
  ("matching: the largest subtree is matched first"))
 ("min-size is ignored"
  "src/matching.lisp"
  "(match-identical base-root target-root min-size level)"
  "(match-identical base-root target-root 1 level)"
  ("matching: a subtree smaller than MIN-SIZE is not matched across the tree"))
 ("nodes of different kinds may be paired"
  "src/matching.lisp"
  "(and (eq (node-kind x) (node-kind y))"
  "(and t"
  ("matching: two nodes are paired only when they have the same kind and label"))
 ("level 1 compares nodes by EQ"
  "src/matching.lisp"
  "  (:method ((level (eql 1)) a b)
    (node-equal a b))"
  "  (:method ((level (eql 1)) a b)
    (eq a b))"
  ("matching: equivalent-p: level 1 is node-equal, so layout does not count"))
 ("aligning children keeps none of the middle"
  "src/matching.lisp"
  "(push (cons (+ start i) (+ start j)) middle)"
  "(progn i j)"
  ("matching: children that line up stay, and the rest are inserted, deleted or replaced"))
 ("equal children left over are not paired"
  "src/matching.lisp"
  "                 (when x
                   (pair-subtrees x y)))))"
  "                 (when x
                   (progn x y)))))"
  ("matching: equal children that don't line up are moved"))
 ("the exact tree edit distance pairs nothing"
  "src/matching.lisp"
  "      (pair (car pair) (cdr pair)))))"
  "      (progn pair))))"
  ("matching: a child that is paired is matched in turn, and so on down"
   "matching: under the budget, the exact tree edit distance pairs what is left"))
 ("wraps are not looked for"
  "src/matching.lisp"
  "    (match-runs target-gap base-gap level)
"
  "    (progn target-gap)
"
  ("matching: a new node around a run of nodes is a wrap"))
 ("unwraps are not looked for"
  "src/matching.lisp"
  "    (match-runs base-gap target-gap level)
"
  "    (progn base-gap)
"
  ("matching: a node taken away from around its children is an unwrap"))
 ("every gap is over the budget"
  "src/matching.lisp"
  "                (getf context :budget))"
  "                (* 0 (getf context :budget)))"
  ("matching: under the budget, the exact tree edit distance pairs what is left"
   "matching: a replace that is not over the budget signals nothing"))
 ("the threshold is ignored"
  "src/matching.lisp"
  "(>= s (getf context :threshold))"
  "(>= s 0)"
  ("matching: over the budget, nodes less similar than the threshold are replaced"))
 ("the last of equally similar nodes is taken"
  "src/matching.lisp"
  "(> s best-similarity)"
  "(>= s best-similarity)"
  ("matching: over the budget, the first of equally similar nodes is taken"))
 ("nodes paired by similarity are not matched in turn"
  "src/matching.lisp"
  "(match-pair best y context)"
  "(progn best y context)"
  ("matching: over the budget, nodes are paired by similarity and matched in turn"))
 ("what is left over in a gap over the budget is not marked"
  "src/matching.lisp"
  "(setf (occ-forced occ) t)"
  "(setf (occ-forced occ) nil)"
  ("matching: a replace over the budget signals diff-fallback and says so"
   "edit-scripts: the provenance of a replace over the budget names the fallback"))
 ("similarity counts the subtrees in common once, not twice"
  "src/matching.lisp"
  "(/ (* 2 common) total)"
  "(/ common total)"
  ("matching: similarity: equal trees give 1, trees with nothing in common give 0"
   "matching: similarity: the Dice coefficient of the subtrees, as a rational"))
 ("similarity counts only the subtrees of its first argument"
  "src/matching.lisp"
  "      (incf total)
      (when (plusp (gethash hash counts 0))"
  "      (when (plusp (gethash hash counts 0))"
  ("matching: similarity is the same both ways"
   "matching: similarity: the Dice coefficient of the subtrees, as a rational"))
 ("a level with no method names another datum"
  "src/matching.lisp"
  "(error 'structural-diff-type-error :datum level :expected-type '(eql 1))"
  "(error 'structural-diff-type-error :datum :level :expected-type '(eql 1))"
  ("matching: a level with no method is a type error, in equivalent-p and diff"))
 ("equivalent-p is always at level 1"
  "src/matching.lisp"
  "  (level-equal-p level a b))"
  "  (level-equal-p 1 a b))"
  ("matching: a level is a method on level-equal-p, and diff and equivalent-p use it"))
 ("the matcher is always at level 1"
  "src/matching.lisp"
  "(context (list :threshold threshold :budget budget :level level))"
  "(context (list :threshold threshold :budget budget :level 1))"
  ("matching: a level is a method on level-equal-p, and diff and equivalent-p use it"))
 ("equal hashes are taken for identical subtrees"
  "src/matching.lisp"
  "(not (level-equal-p level (occ-node candidate) node))"
  "nil"
  ("matching: hash values never choose: trees whose hashes all collide give the same script"))
 ("every other diff is over the budget"
  "src/matching.lisp"
  "(context (list :threshold threshold :budget budget :level level))"
  "(context (list :threshold threshold
                       :budget (if (evenp (setf (get 'match-trees 'calls)
                                                (1+ (get 'match-trees 'calls 0))))
                                   budget
                                   0)
                       :level level))"
  ("matching: the same trees give the same script every time"))
 ("an insert costs 2 in the tree edit distance"
  "src/matching.lisp"
  "(constantly 1) (constantly 1)"
  "(constantly 1) (constantly 2)"
  ("matching: tree edit distance: the example of Zhang and Shasha's paper is 2"
   "properties: trials: a script with its moves counted as deletes and inserts costs no less than the tree edit distance"))
 ("a rename costs 2 in the tree edit distance"
  "src/matching.lisp"
  "(lambda (x y) (if (pairable-p x y) 0 1))"
  "(lambda (x y) (if (pairable-p x y) 0 2))"
  ("matching: tree edit distance: a rename costs 1 and an equal tree costs nothing"))
 ("identical subtrees are paired without their children"
  "src/matching.lisp"
  "(pair-subtrees best occ)"
  "(pair best occ)"
  ("matching: identical subtrees are matched wherever they sit, so they move"))

 ;;; Edit scripts and the edit operations.
 ("diff does not check the level before it starts"
  "src/edits.lisp"
  "  (level-equal-p level base base)
"
  ""
  ("matching: a level with no method is a type error, in equivalent-p and diff"))
 ("the regions of a diff are a list in a list"
  "src/edits.lisp"
  "(make-edit-script edits (equal-regions target provenance level))"
  "(make-edit-script edits (list (equal-regions target provenance level)))"
  ("edit-scripts: a diff is an edit script of edits and equal regions"))
 ("an edit's shape and provenance change places"
  "src/edits.lisp"
  "(:constructor make-edit (kind path place tree shape provenance))"
  "(:constructor make-edit (kind path place tree provenance shape))"
  ("edit-scripts: an edit has a kind, a path, a place, a tree, a shape and a provenance"))
 ("only leaves are equal regions"
  "src/edits.lisp"
  "(if (and partner (level-equal-p level (occ-node partner) (occ-node occ)))"
  "(if (and partner (zerop (length (occ-children occ))))"
  ("edit-scripts: the equal regions are the largest subtrees that are the same in both"
   "edit-scripts: equal trees give no edits and one region, the root"))
 ("trivia are not compared at the top"
  "src/edits.lisp"
  "(or (not (equal (node-trivia a) (node-trivia b)))"
  "(or nil"
  ("edit-scripts: a region whose trivia differ says that its layout changed, and is no edit"))
 ("diff drops the definition"
  "src/edits.lisp"
  "(make-provenance :definition definition :level level)"
  "(make-provenance :definition nil :level level)"
  ("edit-scripts: every edit and region records the definition, the granularity and the level"
   "source-diff: its edits and regions name the definition :common-lisp"))
 ("a forced replace gets the ordinary provenance"
  "src/edits.lisp"
  "(if (occ-forced slot) forced provenance)"
  "provenance"
  ("edit-scripts: the provenance of a replace over the budget names the fallback"))
 ("diff does not check the budget"
  "src/edits.lisp"
  "for datum in (list min-size threshold budget key)"
  "for datum in (list min-size threshold 0 key)"
  ("edit-scripts: diff checks its arguments: a type error names the one that is wrong"))
 ("children left over facing each other are not replaced"
  "src/edits.lisp"
  "                       do (setf (gethash item replaced) slot))"
  "                       do (progn slot item))"
  ("matching: nodes left over facing each other under the budget are replaced"
   "keyed-matching: without a key, forms that differ only in their names keep their places"
   "keyed-matching: the key matters only for the children of the roots"))
 ("what is left over is never deleted"
  "src/edits.lisp"
  "(unless (or (occ-partner slot) (occ-edit slot))"
  "(unless (or (occ-partner slot) (occ-edit slot) t)"
  ("matching: a gap with nothing left over on one side is only inserts or only deletes"))
 ("no child keeps its place"
  "src/edits.lisp"
  "do (setf (occ-stays (aref items k)) t)"
  "do (setf (occ-stays (aref items k)) nil)"
  ("matching: children that line up stay, and the rest are inserted, deleted or replaced"
   "pinned-scripts: small diffs give the same scripts on every implementation"
   "pinned-scripts: random diffs give the same scripts on every implementation"
   "properties: trials: (diff a a) is empty"))
 ("a wrap must bring children of its own"
  "src/edits.lisp"
  "(zerop (length (node-children (edit-tree edit))))"
  "(plusp (length (node-children (edit-tree edit))))"
  ("matching: a new node around a run of nodes is a wrap"
   "rendering: a wrap shows what it takes in, and an unwrap what it lets go, with no moves"))
 ("an unwrap's children may land apart or in another order"
  "src/edits.lisp"
  "(search moves (remove-if-not (lambda (other)
                                                     (equal (edit-place other) place))
                                                   edits))"
  "t"
  ("matching: children that land in another order, or apart, are no unwrap"))
 ("an unwrap is marked as a wrap"
  "src/edits.lisp"
  "(setf (edit-shape e) :unwrap)"
  "(setf (edit-shape e) :wrap)"
  ("matching: a node taken away from around its children is an unwrap"))
 ("a replace takes away and puts nothing in"
  "src/edits.lisp"
  "(push (cons (edit-tree edit) (list nil)) pieces)"
  "nil"
  ("applying-edits: each kind of edit does what it says"
   "applying-edits: every path is a path of the base, whatever comes before it"))
 ("edits that land in one gap land last first"
  "src/edits.lisp"
  "(setf (gethash key landings) (nreverse list))"
  "(setf (gethash key landings) list)"
  ("applying-edits: edits that land in one gap land in the order of the script"
   "properties: trials: applying (diff a b) to a gives b"))
 ("a move into an insert that is not there is an error"
  "src/edits.lisp"
  "                   (values key occ)))))"
  "                   (bad-edit edit :no-such-node)))))"
  ("applying-edits: a move lands inside an insert, and where the insert would be without it"))
 ("a move may not leave a node that is deleted"
  "src/edits.lisp"
  "                                (not (eq (edit-kind edit) :move))))"
  "                                t))"
  ("applying-edits: a move takes its subtree out of a node that is deleted"
   "rendering: a move out of a node that is deleted is marked inside the deleted node"))
 ("only an edit script will do, not a list of edits"
  "src/edits.lisp"
  "(let ((edits (if (typep script 'edit-script) (script-edits script) script)))"
  "(let ((edits (script-edits script)))"
  ("rendering: no edits give the base back as an object, and a list of edits will do"
   "inverting: the inverse of no edits is no edits"))
 ("a node is always made anew"
  "src/edits.lisp"
  "(if (and (= (length children) (length (node-children node)))"
  "(if (and nil (= (length children) (length (node-children node)))"
  ("applying-edits: the base is not changed, and what stays is shared"))
 ("a path that leads nowhere is out of range"
  "src/edits.lisp"
  "              (bad-edit edit :no-such-node))
            (when (and (eq occ root)"
  "              (bad-edit edit :out-of-range))
            (when (and (eq occ root)"
  ("applying-edits: a path that leads nowhere is an edit error"
   "applying-edits: an edit changed by hand into one that makes no sense is an edit error"
   "source-patching: patch-source refuses a script that doesn't fit its base"))
 ("a gap out of range is no such node"
  "src/edits.lisp"
  "                 (bad-edit edit :out-of-range))
               (values (list :at occ gap) occ)"
  "                 (bad-edit edit :no-such-node))
               (values (list :at occ gap) occ)"
  ("applying-edits: a gap out of range is an edit error"))
 ("an edit given twice has another reason"
  "src/edits.lisp"
  "        (bad-edit edit :twice))
      (setf (gethash edit present) t))"
  "        (bad-edit edit :frob))
      (setf (gethash edit present) t))"
  ("applying-edits: two edits on one node, or one edit given twice, is an edit error"))
 ("an edit on the root has another reason"
  "src/edits.lisp"
  "(bad-edit edit :root))"
  "(bad-edit edit :twice))"
  ("applying-edits: an edit on the root other than a replace is an edit error"))
 ("an edit inside what is removed has another reason"
  "src/edits.lisp"
  "                   (bad-edit edit :inside-removed)))
        (loop for occ = (gethash edit under)"
  "                   (bad-edit edit :frob)))
        (loop for occ = (gethash edit under)"
  ("applying-edits: an edit on or into what is deleted or replaced is an edit error"))
 ("a move into itself has another reason"
  "src/edits.lisp"
  "                   (bad-edit edit :cycle))
                 (when other"
  "                   (bad-edit edit :frob))
                 (when other"
  ("applying-edits: a move into itself, or two moves into each other, is an edit error"))
 ("an insert inside an insert is allowed"
  "src/edits.lisp"
  "(when (and (eq kind :insert) (eq (first key) :in))"
  "(when nil"
  ("applying-edits: a place that is not a place, or an insert inside an insert, is malformed"))
 ("an insert of what is not a node is allowed"
  "src/edits.lisp"
  "(or (member kind '(:delete :move :trivia)) (typep (edit-tree edit) 'node))"
  "t"
  ("applying-edits: an edit changed by hand into one that makes no sense is an edit error"))
 ("a script that is not a list names itself in a list"
  "src/edits.lisp"
  "      (error 'structural-diff-type-error :datum script
                                         :expected-type '(or edit-script list))"
  "      (error 'structural-diff-type-error :datum (list script)
                                         :expected-type '(or edit-script list))"
  ("applying-edits: apply-edits checks the types of its arguments"))
 ("what is not a node is named in a list"
  "src/edits.lisp"
  "(error 'structural-diff-type-error :datum object :expected-type 'node)"
  "(error 'structural-diff-type-error :datum (list object) :expected-type 'node)"
  ("inverting: invert checks its arguments as apply-edits does"
   "edit-scripts: diff checks its arguments: a type error names the one that is wrong"))
 ("invert makes the script the wrong way round"
  "src/edits.lisp"
  "(script-from-matching new-base new-target provenance level t)"
  "(script-from-matching new-target new-base provenance level t)"
  ("inverting: the inverse of a diff makes the target back into the base"
   "inverting: the inverse of a script made by hand undoes it"
   "properties: trials: the inverse of (diff a b) makes b back into a"))
 ("invert drops the definition"
  "src/edits.lisp"
  "                               (make-provenance :definition (provenance-definition old)"
  "                               (make-provenance :definition nil"
  ("inverting: the inverse keeps the definition and the level"
   "inverting: the inverse of no edits is no edits"))
 ("every two edits overlap"
  "src/edits.lisp"
  "(or (and source (edit-source b) (equal source (edit-source b))"
  "(or (and t"
  ("overlapping: edits on different nodes don't overlap"))
 ("two edits on one node overlap only when their paths are one object"
  "src/edits.lisp"
  "(equal source (edit-source b))"
  "(and (equal source (edit-source b)) (eq (edit-kind a) (edit-kind b)))"
  ("overlapping: two edits on one node overlap"))
 ("landing under what is removed is no overlap"
  "src/edits.lisp"
  "(and removed landing (under-p removed landing))"
  "nil"
  ("overlapping: an edit on or into a node that is deleted or replaced overlaps, either way round"
   "properties: trials: any subset of edits that don't overlap applies to a tree"))
 ("a move out of a deleted node overlaps it"
  "src/edits.lisp"
  "(not (and (eq (edit-kind b) :delete) (eq (edit-kind a) :move)))"
  "t"
  ("overlapping: a move out of a node that is deleted does not overlap"))
 ("a move into an insert does not overlap it"
  "src/edits.lisp"
  "(eq (second (edit-place a)) b)"
  "nil"
  ("overlapping: a move into an insert overlaps the insert"))
 ("edits-overlap-p always names its first argument"
  "src/edits.lisp"
  ":datum (if (typep a 'edit) b a) :expected-type 'edit"
  ":datum a :expected-type 'edit"
  ("overlapping: edits-overlap-p is a type error on what is not an edit"))
 ("the granularity is printed as another keyword"
  "src/edits.lisp"
  "(printable (provenance-granularity provenance))"
  "(printable :nodes)"
  ("printing-scripts: a script prints as plain data"))
 ("the position of an insert is printed one too high"
  "src/edits.lisp"
  "(list* :in position (cddr place))"
  "(list* :in (1+ position) (cddr place))"
  ("printing-scripts: an insert that a move lands in is written as its position"
   "properties: trials: a script read back from its print applies the same"))
 ("the source range is printed under another key"
  "src/edits.lisp"
  "(list :source-range (printable (node-source-range node))))"
  "(list :range (printable (node-source-range node))))"
  ("printing-scripts: the source range and the trivia of a node are printed when they are there"))
 ("a provenance is read back at level 2"
  "src/edits.lisp"
  ":level level :fallback fallback)"
  ":level 2 :fallback fallback)"
  ("printing-scripts: a script read back prints the same and applies the same"))
 ("the kind of a node is printed as a vector"
  "src/edits.lisp"
  "(list :node (printable (node-kind node))"
  "(list :node (vector (node-kind node))"
  ("printing-scripts: the printed script reads back under standard I/O syntax"))
 ("an uninterned symbol counts as printable"
  "src/edits.lisp"
  "(symbol (and (symbol-package object) t))"
  "(symbol t)"
  ("printing-scripts: what does not print readably is a type error"
   "printing-scripts: a label that does not print readably, wherever it is in a list, is a type error"))
 ("a form of another kind is read as a script"
  "src/edits.lisp"
  "(unless (and (eql (proper-length form) 3) (eq (first form) :edit-script)"
  "(unless (and (eql (proper-length form) 3)"
  ("printing-scripts: a form of another shape is an edit error that names the part that is wrong"))
 ("a region read back never says that its layout changed"
  "src/edits.lisp"
  "(and (fourth region-form) t)"
  "nil"
  ("printing-scripts: a region read back says whether its layout changed, as T or NIL"))
 ("a move into an insert that is not in the script has another reason"
  "src/edits.lisp"
  "                                         (bad-edit edit :malformed))
                                       (list* :in position"
  "                                         (bad-edit edit :frob))
                                       (list* :in position"
  ("printing-scripts: a script whose move lands in an insert that is not in it can't be printed"))
 ("a delete keeps the child"
  "src/edits.lisp"
  "((null edit)"
  "((or (null edit) (eq (edit-kind edit) :delete))"
  ("applying-edits: each kind of edit does what it says"
   "applying-edits: every path is a path of the base, whatever comes before it"))
 ("an empty script is not empty"
  "src/edits.lisp"
  "(let ((edits (if (typep script 'edit-script) (script-edits script) script)))"
  "(let ((edits (if (typep script 'edit-script) (or (script-edits script) (list :none)) script)))"
  ("applying-edits: an edit list and an empty script leave the tree as it is"
   "source-rendering: an empty text shows as nothing"))

 ;;; The marker tree.
 ("an insert is marked with two pluses"
  "src/rendering.lisp"
  "(:insert (format stream \"{+~@[~A~] ~S}\" side (first parts)))"
  "(:insert (format stream \"{++~@[~A~] ~S}\" side (first parts)))"
  ("rendering: an insert, a delete and a replace are marked where they happen"))
 ("a replace of the root is shown the wrong way round"
  "src/rendering.lisp"
  "(list (plain base source-p)"
  "(list (plain (edit-tree replacement) source-p)"
  ("rendering: a replace of the root is a marker in place of the tree"))
 ("moves are numbered by twos"
  "src/description.lisp"
  "(flet ((group (kind)
               (list kind (incf (getf counts kind)))))"
  "(flet ((group (kind)
               (list kind (incf (getf counts kind) 2))))"
  ("rendering: a move is marked where it leaves and where it lands, numbered in script order"
   "rendering: a marker has a kind, a number and parts"))
 ("a moved node shows its changes where it leaves"
  "src/rendering.lisp"
  "(list (plain (occ-node occ) source-p)))"
  "(list (from-base occ)))"
  ("rendering: a moved node shows its own changes where it lands and as it was where it leaves"))
 ("a deleted node is shown as it was"
  "src/rendering.lisp"
  "nil (list (from-base occ)))))))))"
  "nil (list (plain (occ-node occ) source-p)))))))))"
  ("rendering: a move out of a node that is deleted is marked inside the deleted node"))
 ("an unwrap is shown as a delete"
  "src/rendering.lisp"
  "(if (eq (kind edit) :unwrap) :unwrap :delete)"
  "(if (eq (kind edit) :unwrap) :delete :delete)"
  ("rendering: a wrap shows what it takes in, and an unwrap what it lets go, with no moves"))
 ("a wrap loses what it takes in"
  "src/rendering.lisp"
  "(:wrap (with-trivia occ (from-base occ)))"
  "(:wrap '())"
  ("rendering: a wrap shows what it takes in, and an unwrap what it lets go, with no moves"))
 ("nothing lands inside an insert"
  "src/rendering.lisp"
  "(gethash (list :in insert path gap) landings)"
  "nil"
  ("rendering: a move into an insert is marked inside the insert"))
 ("a vector is shown as a list"
  "src/rendering.lisp"
  "(object-from-parts (node-kind node) (node-label node) parts nil)"
  "(object-from-parts (if (eq (node-kind node) :vector) :list (node-kind node))
                         (node-label node) parts nil)"
  ("rendering: vectors and dotted lists keep their shape"))
 ("an instance marker loses its class"
  "src/rendering.lisp"
  "(make-marker :instance nil (cons (node-label node) parts))"
  "(make-marker :instance nil parts)"
  ("rendering: an instance is shown as a marker with its class and its parts"))
 ("a marker prints its own way even readably"
  "src/rendering.lisp"
  "(if *print-readably*
      (call-next-method)
      (let ((parts"
  "(if nil
      (call-next-method)
      (let ((parts"
  ("rendering: printed readably, a marker is a structure that reads back"))
 ("a marker has no keyword constructor, so #S can't read it back"
  "src/rendering.lisp"
  "                   (:constructor make-marker-from-keys)
"
  ""
  ("rendering: printed readably, a marker is a structure that reads back"))
 ("render-markers takes only a script"
  "src/description.lisp"
  "(let ((edits (edit-list script))"
  "(let ((edits (script-edits script))"
  ("rendering: no edits give the base back as an object, and a list of edits will do"))
 ("render-markers does not check deletes"
  "src/description.lisp"
  "(unless (or (stringp base) (typep base 'node))
    (error"
  "(unless t
    (error"
  ("rendering: edits that don't fit, and what is not a node or a script, are errors"))
 ("render-markers makes a marker of a node of a kind it does not know"
  "src/rendering.lisp"
  "((eq (node-kind node) :instance)"
  "((member (node-kind node) '(:instance :paragraph))"
  ("rendering: a node of a kind the front end does not make is a type error"))
 ("a character leaf cannot be rendered"
  "src/rendering.lisp"
  "(object-from-parts (node-kind node) (node-label node) parts nil)"
  "(if (characterp (node-label node)) (error \"a character\") (object-from-parts (node-kind node) (node-label node) parts nil))"
  ("rendering: trials: every diff of random trees renders"))
 ;;; The source front end.
 ("source-encoding-error leaves the errors"
  "src/conditions.lisp"
  "(define-condition source-encoding-error (structural-diff-error)"
  "(define-condition source-encoding-error (structural-diff-condition)"
  ("conditions: source-encoding-error is an error under the root and not a type-error"
   "source-files: read-source-file signals source-encoding-error at the first octet that isn't UTF-8"))
 ("the report of source-encoding-error leaves out the offset"
  "src/conditions.lisp"
  "The source is not well-formed UTF-8 at octet ~D."
  "The source is not well-formed UTF-8.~*"
  ("conditions: source-encoding-error carries the offset, which defaults to NIL, and reports it"
   "source-files: read-source-file signals source-encoding-error at the first octet that isn't UTF-8"))
 ("the top-level forms come in reverse order"
  "src/source.lisp"
  "(make-node :source :children (nreverse children)"
  "(make-node :source :children children"
  ("source: the root is :source and its children are the top-level forms"))
 ("the trivia after the last form is lost"
  "src/source.lisp"
  "(setf end pieces)
          (return))"
  "(setf end nil)
          (return))"
  ("source: an empty text, and one of trivia alone, have no forms"
   "source: trivia after the last form belongs to the root"))
 ("a list with a consing dot stays a :list"
  "src/source.lisp"
  "(setf kind :dotted-list"
  "(setf kind :list"
  ("source: lists, dotted lists and vectors keep their elements in order"))
 ("a leaf's label is upcased"
  "src/source.lisp"
  "(make-node kind :label (subseq *text* start end)"
  "(make-node kind :label (string-upcase (subseq *text* start end))"
  ("source: a label is the text as written, so case and escapes are kept"
   "source: a number token keeps its text and is never reprinted"
   "source-diff: diff-source gives the script and the trees of both texts"))
 (",. is read as a comma and a token"
  "src/source.lisp"
  "(find (char *text* (1+ start)) \"@.\")"
  "(find (char *text* (1+ start)) \"@\")"
  ("source: the prefixes each have their kind, with the label as written"))
 ("a bit vector is read as a symbol"
  "src/source.lisp"
  "(values (leaf :bit-vector start end before) end)"
  "(values (leaf :symbol start end before) end)"
  ("source: strings, characters, bit vectors and label references are leaves"))
 ("only e is an exponent marker"
  "src/source.lisp"
  "\"defslDEFSL\""
  "\"eE\""
  ("source: number tokens follow the standard's syntax, at base 10"))
 ("a point with an exponent needs no digit"
  "src/source.lisp"
  "(or (null point) (< start point) (< (1+ point) marker))"
  "t"
  ("source: tokens that only look like numbers are symbols"))
 ("a sign and a point make an integer"
  "src/source.lisp"
  "(digits-p string start (1- end))"
  "(<= start (1- end))"
  ("source: tokens that only look like numbers are symbols"))
 ("#x reads in base 10"
  "src/source.lisp"
  "(#\\x 16)"
  "(#\\x 10)"
  ("source: #B, #O, #X and #nR read rationals in their radix, kept as written"))
 ("#+ is followed by one object"
  "src/source.lisp"
  "(read-prefixed :reader-conditional start after 2 before)"
  "(read-prefixed :reader-conditional start after 1 before)"
  ("source: #+ and #- keep their feature expression and their form, whatever the features"
   "source: the prefixes each have their kind, with the label as written"))
 ("#. evaluates the form after it"
  "src/source.lisp"
  "(#\\. (read-prefixed :read-eval start after 1 before))"
  "(#\\. (ignore-errors (eval (let ((*package* (find-package \"CL-STRUCTURAL-DIFF/TESTS\"))) (read-from-string *text* t nil :start after)))) (read-prefixed :read-eval start after 1 before))"
  ("source: #. is read and never evaluated"))
 ("every token is interned"
  "src/source.lisp"
  "(let ((text (subseq *text* start end)))"
  "(let ((text (subseq *text* start end))) (intern (string-upcase text) \"CL-USER\")"
  ("source: reading interns no symbol and makes no package"))
 ("a line comment is another kind of piece"
  "src/source.lisp"
  "(push (list :comment (subseq *text* from index)) pieces)"
  "(push (list :line-comment (subseq *text* from index)) pieces)"
  ("source: trivia before a node is its :before, split into pieces"
   "source: trivia before a closing parenthesis and before a dot belongs to the list"
   "source: trivia after the last form belongs to the root"))
 ("block comments don't nest"
  "src/source.lisp"
  "(char= next #\\|))
               (incf depth)"
  "(char= next #\\|))
               (setf depth 1)"
  ("source: block comments nest, and an unended one is not trivia"))
 ("a byte order mark is trivia anywhere"
  "src/source.lisp"
  "(and (zerop index) (= (char-code char) #xFEFF))"
  "(= (char-code char) #xFEFF)"
  ("source: a byte order mark at the start is trivia, and elsewhere it is not"))
 ("a list's label is its whole text"
  "src/source.lisp"
  "(make-node kind :label (and (eq kind :vector) (subseq *text* start label-end))"
  "(make-node kind :label (subseq *text* start index)"
  ("source: nodes that differ only in trivia are equal, and trivia is plain data"
   "source-properties: trials: a change of layout alone gives an equal tree"))
 ("lines count from 0"
  "src/source.lisp"
  "(values (1+ low) (- offset (aref *line-starts* low)))"
  "(values low (- offset (aref *line-starts* low)))"
  ("source: a range is the offsets and the lines and columns of both ends"
   "source: a range leaves out the :before trivia and holds the :end trivia"
   "source: lines end at LF, at CR LF and at CR alone"
   "source-properties: trials: every node's range is where the generator put it"))
 ("a list's range stops before its closing parenthesis"
  "src/source.lisp"
  ":source-range (range-between start index)
                            :trivia (make-trivia :before before :dot dot :end end)"
  ":source-range (range-between start (1- index))
                            :trivia (make-trivia :before before :dot dot :end end)"
  ("source: a range is the offsets and the lines and columns of both ends"
   "source: a range leaves out the :before trivia and holds the :end trivia"))
 ("a carriage return alone ends no line"
  "src/source.lisp"
  "(and (char= char #\\Return)
                       (or (= (1+ index) length)"
  "(and nil (char= char #\\Return)
                       (or (= (1+ index) length)"
  ("source: lines end at LF, at CR LF and at CR alone"))
 ("a code point past #xFFFF counts as two"
  "src/source.lisp"
  "               (incf count)))"
  "               (incf count (if (> (char-code (char text (1- index))) #xFFFF) 2 1))))"
  ("source: offsets and columns count code points, so a surrogate pair is one"
   "source-files: read-source-file reads a UTF-8 file and gives its text too"))
 ("a surrogate pair counts as two code points"
  "src/source.lisp"
  "(let ((next (nth-value 1 (code-point-at text index length))))"
  "(let ((next (1+ index)))"
  ("source: a surrogate pair held as two characters counts as one code point"))
 ("a range may have fewer than six parts"
  "src/source.lisp"
  "(and (null tail) (= count 6))"
  "(and (null tail) (<= count 6))"
  ("source: the readers of a range take it apart, and reject what is not one"))
 ("the white space after an opaque region in a list is lost"
  "src/source.lisp"
  "(setf end (and (< stop close)"
  "(setf end (and nil (< stop close)"
  ("source: an unknown reader macro in a list is opaque to the end of the list"))
 ("the scan takes #\\x as two characters"
  "src/source.lisp"
  "(incf index 3))"
  "(incf index 2))"
  ("source: the scan for the end of a list skips strings, |...|, escapes, comments and #\\x"))
 ("an opaque region at top level runs to any open parenthesis"
  "src/source.lisp"
  "(line-end-p (char *text* (1- index))))"
  "t)"
  ("source: a form that can't be read at top level is opaque to the next line that starts with ("))
 ("an unended |...| ends at the end of the text"
  "src/source.lisp"
  "(when (>= index *length*)
                   (fail-to-end))
                 (let ((inner (char *text* index)))
                   (cond ((char= inner #\\|)
                          (incf index)"
  "(when (>= index *length*)
                   (return-from token-end (values index t)))
                 (let ((inner (char *text* index)))
                   (cond ((char= inner #\\|)
                          (incf index)"
  ("source: text that ends inside a form is opaque from that form on"))
 ("a backslash inside |...| in a token escapes nothing"
  "src/source.lisp"
  "((char= inner #\\\\)
                          (when (>= (1+ index) *length*)
                            (fail-to-end))
                          (incf index 2))"
  "((char= inner #\\\\)
                          (when (>= (1+ index) *length*)
                            (fail-to-end))
                          (incf index 1))"
  ("source: escapes inside |...| and strings are followed, in a token and in the scan"))
 ("every character after # is an unknown reader macro"
  "src/source.lisp"
  "(if (or (whitespace-char-p char) (find char \")<|\"))"
  "(if nil"
  ("source: what the standard calls an error is opaque and unparseable"))
 ("every character after # is unparseable"
  "src/source.lisp"
  "(if (or (whitespace-char-p char) (find char \")<|\"))"
  "(if t"
  ("source: every other character after # is a reader macro the reader doesn't know"
   "source: an opaque region signals diff-fallback from :common-lisp to :text"))
 ("diff-fallback names the comparisons the other way round"
  "src/source.lisp"
  ":from :common-lisp :to :text"
  ":from :text :to :common-lisp"
  ("source: an opaque region signals diff-fallback from :common-lisp to :text"))
 ("write-source returns the tree when it writes to a stream"
  "src/source.lisp"
  "(progn (write-node tree stream) nil)"
  "(progn (write-node tree stream) tree)"
  ("source: write-source gives the text back, to a string or to a stream"))
 ("a list's :end trivia is not written"
  "src/source.lisp"
  "(write-pieces (getf trivia :end) stream)
       (write-char #\\) stream)"
  "(write-char #\\) stream)"
  ("source: write-source writes a node made of others, and refuses what isn't source"
   "source-pair-generator: the texts of its pairs read without fail and round-trip"))
 ("the root's :end trivia is not written"
  "src/source.lisp"
  "(unless (member (node-kind node) '(:list :dotted-list :vector))
      (write-pieces (getf trivia :end) stream))"
  "nil"
  ("source: round-trip-p is true of text that round-trips, opaque regions included"))
 ("the offset of a difference is cut short"
  "src/source.lisp"
  "(min index (length text))"
  "(min index (1- (length text)))"
  ("source: a round trip that differs gives NIL and the offset in code points"))
 ("read-source takes what is not a string"
  "src/source.lisp"
  "(unless (stringp text)
    (error 'structural-diff-type-error :datum text :expected-type 'string))
  (let* ((*text*"
  "(let* ((*text*"
  ("source: the readers and round-trip-p take only strings"))
 ("a source range is a vector"
  "src/source.lisp"
  "(list from to start-line start-column end-line end-column)"
  "(vector from to start-line start-column end-line end-column)"
  ("source: a diff of two source trees applies, and prints and reads back with its trivia"
   "source: a range is the offsets and the lines and columns of both ends"))
 ("two octets decode as one"
  "src/source.lisp"
  "((<= #xC2 first #xDF) 2)"
  "((<= #xC2 first #xDF) 1)"
  ("source-files: decode-utf-8 decodes every length of sequence, and a byte order mark"))
 ("#xF4 starts no sequence"
  "src/source.lisp"
  "((<= #xF0 first #xF4) 4)"
  "((<= #xF0 first #xF3) 4)"
  ("source-files: decode-utf-8 takes the ends of each range"))
 ("an overlong sequence after #xE0 is taken"
  "src/source.lisp"
  "(case first (#xE0 #xA0) (#xF0 #x90) (t #x80))"
  "(case first (#xF0 #x90) (t #x80))"
  ("source-files: decode-utf-8 refuses what is not well-formed, at the octet that starts it"))
 ("the dot's trivia is not written"
  "src/source.lisp"
  "(write-pieces (getf trivia :dot) stream)"
  ""
  ("source-files: every file of source in the checkout round-trips"))
 ("#C is a reader macro the reader doesn't know"
  "src/source.lisp"
  "(#\\c (read-prefixed :complex start after 1 before))"
  ""
  ("source-files: every file of source in the checkout reads with nothing opaque"
   "source: the prefixes each have their kind, with the label as written"))
 ("trivia keeps no :dot"
  "src/source.lisp"
  "(and dot (list :dot dot))"
  "nil"
  ("source-properties: trials: generated text reads back as it was described"
   "source-properties: trials: generated text round-trips"
   "source: trivia before a closing parenthesis and before a dot belongs to the list"))
 ("#' is read as a quote"
  "src/source.lisp"
  "(#\\' (read-prefixed :function start after 1 before))"
  "(#\\' (read-prefixed :quote start after 1 before))"
  ("source-properties: trials: on standard syntax the tree has the shape CL:READ gives"
   "source: the prefixes each have their kind, with the label as written"))
 ;;; The tests' own helpers for the source front end.
 ("lines-and-columns takes a surrogate pair as two characters"
  "tests/source.lisp"
  "(incf index (if pair 2 1))"
  "(incf index 1)"
  ("source-properties: lines-and-columns counts a surrogate pair held as two characters as one"))
 ;;; The generator of source text.
 ("source-text writes no open parenthesis"
  "tests/generators/source.lisp"
  "(when (member kind '(:list :dotted-list))
                        (put \"(\"))"
  ""
  ("source-generators: source-text prints a description and gives every node's range"))
 ("source-text counts a code point past #xFFFF as two"
  "tests/generators/source.lisp"
  "             (incf count))
    count))"
  "             (incf count (if (> (char-code (char string (1- index))) #xFFFF) 2 1)))
    count))"
  ("source-generators: source-text counts code points, so a surrogate pair is one"))
 ("source-text counts a surrogate pair as two"
  "tests/generators/source.lisp"
  "(incf index 2)"
  "(progn (incf index 2) (incf count))"
  ("source-generators: source-text counts a surrogate pair held as two characters as one code point"))
 ("the generator picks with CL:RANDOM"
  "tests/generators/source.lisp"
  "(nth (rng-below rng (length list)) list)"
  "(nth (random (length list)) list)"
  ("source-generators: one seed gives one description"))
 ("the root's trivia is put before it"
  "tests/generators/source.lisp"
  "(list :source nil forms nil nil end)"
  "(list :source nil forms end nil nil)"
  ("source-generators: a description's root is of kind :source, with nothing before it"
   "source-properties: trials: generated text reads back as it was described"))
 ("#. is never drawn"
  "tests/generators/source.lisp"
  "(:read-eval \"#.\" 1)"
  ""
  ("source-generators: every kind of node is drawn"))
 ("a block comment is drawn as a line comment"
  "tests/generators/source.lisp"
  "(list :block-comment (pick rng"
  "(list :comment (pick rng"
  ("source-generators: every kind of trivia is drawn"))
 ("standard text gets comments"
  "tests/generators/source.lisp"
  "(when standard
      (return-from random-trivia"
  "(when nil
      (return-from random-trivia"
  ("source-generators: standard text has only the kinds CL:READ reads plainly, and white space"))
 ("standard text has no #'"
  "tests/generators/source.lisp"
  "'((:quote \"'\" 1) (:function \"#'\" 1))"
  "'((:quote \"'\" 1))"
  ("source-generators: standard text draws every one of its kinds"))

 ;;; Keys and :TRIVIA edits in matching and edit scripts, and the source
 ;;; diff.
 ("an identical subtree at the same index under the partner of the parent is not preferred"
  "src/matching.lisp"
  "(= (occ-index candidate) (occ-index occ))"
  "t"
  ("matching: of equal subtrees under the partner of the parent, the one at the same index comes before the others"))
 ("the key is not used"
  "src/matching.lisp"
  "(let ((keyed (and key (match-keys base-root target-root key))))"
  "(let ((keyed nil))"
  ("keyed-matching: with a key, the children of the roots with the same key are paired first"
   "keyed-matching: a key that comes more than once pairs the first with the first"
   "source-diff: definitions that change places move whole, keyed by name"))
 ("a key that comes more than once pairs the first with the last"
  "src/matching.lisp"
  "(setf (gethash k by-key) (nreverse list))"
  "(setf (gethash k by-key) list)"
  ("keyed-matching: a key that comes more than once pairs the first with the first"))
 ("children with the same key are paired even when they may not be"
  "src/matching.lisp"
  "(when (and y (pairable-p x y))"
  "(when y"
  ("keyed-matching: children with the same key that can't be paired are left to the other steps"))
 ("children paired by key are not matched inside"
  "src/matching.lisp"
  "(loop for (x . y) in keyed
              do (match-pair x y context))"
  "nil"
  ("keyed-matching: with a key, the children of the roots with the same key are paired first"
   "keyed-matching: a key that comes more than once pairs the first with the first"
   "source-diff-properties: trials: definitions in another order give only moves and trivia edits"))
 ("diff does not check its key"
  "src/edits.lisp"
  "(integer 0) (or function symbol))"
  "(integer 0) t)"
  ("keyed-matching: diff checks its key: a type error names it"))
 ("a :trivia edit gives the old trivia"
  "src/edits.lisp"
  "(emit :trivia (occ-path b) nil (node-trivia (occ-node y)))"
  "(emit :trivia (occ-path b) nil (node-trivia (occ-node b)))"
  ("trivia-edits: with :trivia, each node that stays and whose trivia differs gets a :trivia edit"
   "trivia-edits: a moved node takes its new trivia with it"
   "trivia-edits: apply-edits gives a node its new trivia"))
 ("every node that stays gets a :trivia edit"
  "src/edits.lisp"
  "(not (equal (node-trivia (occ-node b)) (node-trivia (occ-node y)))))"
  "t)"
  ("trivia-edits: with :trivia, each node that stays and whose trivia differs gets a :trivia edit"
   "source-diff: keyword arguments go on to diff"
   "source-diff: definitions that change places move whole, keyed by name"))
 ("diff always makes :trivia edits"
  "src/edits.lisp"
  "(when (and trivia
"
  "(when (and t
"
  ("trivia-edits: without :trivia, a change of trivia is no edit, as before"))
 ("two :trivia edits of one node are allowed"
  "src/edits.lisp"
  "(when (gethash occ retrivia)"
  "(when nil"
  ("trivia-edits: apply-edits refuses a :trivia edit of no node, twice on one node, or on what is deleted"))
 ("a :trivia edit of no node is not refused"
  "src/edits.lisp"
  "(unless occ
              (bad-edit edit :no-such-node))
            (when (gethash occ retrivia)"
  "(when (gethash occ retrivia)"
  ("trivia-edits: apply-edits refuses a :trivia edit of no node, twice on one node, or on what is deleted"))
 ("the look up of a :trivia edit starts at its parent"
  "src/edits.lisp"
  "(loop for occ = (and source (if (eq (edit-kind edit) :trivia)"
  "(loop for occ = (and source (if nil"
  ("trivia-edits: apply-edits refuses a :trivia edit of no node, twice on one node, or on what is deleted"
   "source-diff-properties: trials: patching with (diff-source a b) gives b exactly"))
 ("a :trivia edit counts as removing its node"
  "src/edits.lisp"
  "(unless (member kind '(:insert :trivia))"
  "(unless (member kind '(:insert))"
  ("trivia-edits: apply-edits gives a node its new trivia"
   "source-patching: the script diff-source makes gives the target text exactly"
   "source-diff-properties: trials: patching with (diff-source a b) gives b exactly"))
 ("apply-edits leaves out new trivia"
  "src/edits.lisp"
  "(cons (if edit"
  "(cons (if nil"
  ("trivia-edits: a moved node takes its new trivia with it"
   "trivia-edits: a :trivia edit and a move of one node don't overlap, and apply together"
   "trivia-edits: apply-edits gives a node its new trivia"))
 ("apply-edits gives the old trivia"
  "src/edits.lisp"
  ":trivia (edit-tree edit)
                                                :children"
  ":trivia (node-trivia node)
                                                :children"
  ("trivia-edits: a moved node takes its new trivia with it"
   "trivia-edits: a :trivia edit and a move of one node don't overlap, and apply together"
   "trivia-edits: apply-edits gives a node its new trivia"))
 ("invert makes no :trivia edits"
  "src/edits.lisp"
  "(script-from-matching new-base new-target provenance level t)"
  "(script-from-matching new-base new-target provenance level nil)"
  ("trivia-edits: invert takes the trivia back"))
 ("a :trivia edit and a move of one node overlap"
  "src/edits.lisp"
  "(not (and (member (edit-kind a) '(:trivia :move))"
  "(not (and nil"
  ("trivia-edits: a :trivia edit and a move of one node don't overlap, and apply together"))
 ("two :trivia edits of one node don't overlap"
  "src/edits.lisp"
  "(not (eq (edit-kind a) (edit-kind b))))))"
  "t)))"
  ("trivia-edits: two :trivia edits of one node overlap, and so do a :trivia edit and a delete of it"))
 ("a :trivia edit prints its trivia as a tree"
  "src/edits.lisp"
  "(if (eq (edit-kind edit) :trivia)
                                (printable (edit-tree edit))"
  "(if nil
                                (printable (edit-tree edit))"
  ("trivia-edits: a script with :trivia edits prints and reads back"))
 ("sexp-to-script takes a :trivia edit with a place or a shape"
  "src/edits.lisp"
  "(and (null (third form)) (null (fifth form)))"
  "t"
  ("trivia-edits: sexp-to-script refuses a :trivia edit with a place or a shape"))
 ("sexp-to-script reads the trivia of a :trivia edit as a tree"
  "src/edits.lisp"
  "(if (eq (first form) :trivia)
                 (fourth form)"
  "(if nil
                 (fourth form)"
  ("trivia-edits: a script with :trivia edits prints and reads back"))
 ("fold-token does not make letters upper case"
  "src/source-diff.lisp"
  "(write-char (if (char<= #\\a char #\\z) (char-upcase char) char) out)"
  "(write-char char out)"
  ("source-keys: a definition is keyed by its operator and its name"
   "source-keys: in-package is keyed by its argument"
   "source-keys: trivia is no part of a key"))
 ("fold-token keeps backslashes"
  "src/source-diff.lisp"
  "((and (char= char #\\\\) (< (1+ index) length))"
  "((and nil (< (1+ index) length))"
  ("source-keys: symbols are folded as the standard reader folds them, and the operator loses its package"))
 ("fold-token ignores vertical bars"
  "src/source-diff.lisp"
  "(setf escaped (not escaped)))"
  "(setf escaped escaped))"
  ("source-keys: symbols are folded as the standard reader folds them, and the operator loses its package"))
 ("fold-token finds no package marker"
  "src/source-diff.lisp"
  "(setf after-marker count)"
  "(setf after-marker 0)"
  ("source-keys: symbols are folded as the standard reader folds them, and the operator loses its package"
   "source-diff: a respelled operator or name still pairs its form"))
 ("fold-token makes escaped letters upper case"
  "src/source-diff.lisp"
  "(escaped
                      (write-char char out)"
  "(escaped
                      (write-char (char-upcase char) out)"
  ("source-keys: symbols are folded as the standard reader folds them, and the operator loses its package"))
 ("canonical leaves out the dot"
  "src/source-diff.lisp"
  "(write-string \". \" out)"
  "(write-string \"\" out)"
  ("source-keys: a method is keyed by its qualifiers and required specializers too"))
 ("canonical puts a dash between children"
  "src/source-diff.lisp"
  "(write-char #\\Space out))
                             (when (and (eq (node-kind node) :dotted-list)"
  "(write-char #\\- out))
                             (when (and (eq (node-kind node) :dotted-list)"
  ("source-keys: a definition is keyed by its operator and its name"
   "source-keys: each #+ or #- around a form comes first in its key"
   "source-keys: a method is keyed by its qualifiers and required specializers too"))
 ("canonical does not fold symbols"
  "src/source-diff.lisp"
  "(:symbol (write-string (fold-token label) out))"
  "(:symbol (write-string label out))"
  ("source-keys: a definition is keyed by its operator and its name"
   "source-keys: in-package is keyed by its argument"
   "source-keys: trivia is no part of a key"))
 ("canonical leaves out the labels of other nodes"
  "src/source-diff.lisp"
  "(when label
                      (write-string label out))
                    (loop"
  "(loop"
  ("source-keys: in-package is keyed by its argument"))
 ("method-key does not stop at a lambda list keyword"
  "src/source-diff.lisp"
  "(char= (char (node-label parameter) 0) #\\&))"
  "nil)"
  ("source-keys: a method is keyed by its qualifiers and required specializers too"))
 ("method-key gives an unspecialized parameter's name"
  "src/source-diff.lisp"
  "(push \"T\" specializers)"
  "(push (canonical parameter) specializers)"
  ("source-keys: a method is keyed by its qualifiers and required specializers too"))
 ("method-key leaves out the qualifiers"
  "src/source-diff.lisp"
  "(push (canonical child) qualifiers)"
  "nil"
  ("source-keys: trivia is no part of a key"
   "source-keys: a method is keyed by its qualifiers and required specializers too"))
 ("a method is keyed like a function"
  "src/source-diff.lisp"
  "(and (string= operator \"DEFMETHOD\")"
  "(and nil"
  ("source-keys: trivia is no part of a key"
   "source-keys: a method is keyed by its qualifiers and required specializers too"))
 ("in-package has no key"
  "src/source-diff.lisp"
  "((string= operator \"IN-PACKAGE\")"
  "((string= operator \"NO-SUCH-OPERATOR\")"
  ("source-keys: in-package is keyed by its argument"))
 ("any operator keys its form"
  "src/source-diff.lisp"
  "(string= operator \"DEF\" :end1 3)"
  "t"
  ("source-keys: other forms have no key"))
 ("a name of any kind keys its form"
  "src/source-diff.lisp"
  "(member (node-kind name) '(:symbol :list))"
  "t"
  ("source-keys: other forms have no key"
   "source-keys: a definition is keyed by its operator and its name"))
 ("the operator keeps its package prefix"
  "src/source-diff.lisp"
  "(subseq text after)"
  "text"
  ("source-keys: symbols are folded as the standard reader folds them, and the operator loses its package"
   "source-diff: a respelled operator or name still pairs its form"))
 ("a guard's feature expression is left out of the key"
  "src/source-diff.lisp"
  "(push (list (node-label node) (canonical (aref (node-children node) 0))) guards)"
  "(push (list (node-label node)) guards)"
  ("source-keys: each #+ or #- around a form comes first in its key"))
 ("guards come last first"
  "src/source-diff.lisp"
  "(and key (append (nreverse guards) key))"
  "(and key (append guards key))"
  ("source-keys: each #+ or #- around a form comes first in its key"))
 ("top-level-key does not check its argument"
  "src/source-diff.lisp"
  "(check-node node)
  (let ((guards"
  "(let ((guards"
  ("source-keys: top-level-key checks its argument"))
 ("any node is taken as a tree of source"
  "src/source-diff.lisp"
  "((and (typep object 'node) (eq (node-kind object) :source)) object)"
  "((typep object 'node) object)"
  ("source-diff: diff-source checks its texts"))
 ("diff-source pairs no forms by key"
  "src/source-diff.lisp"
  ":key #'top-level-key"
  ":key nil"
  ("source-diff: definitions that change places move whole, keyed by name"
   "source-diff: the same definition under another guard is another form"
   "source-diff: a respelled operator or name still pairs its form"))
 ("diff-source makes no :trivia edits"
  "src/source-diff.lisp"
  ":trivia t)))"
  ":trivia nil)))"
  ("source-diff-properties: trials: definitions in another order give only moves and trivia edits"
   "source-diff: definitions that change places move whole, keyed by name"
   "source-diff: the same definition under another guard is another form"))
 ("diff-source drops its keyword arguments"
  "src/source-diff.lisp"
  "(append keys (list :definition :common-lisp"
  "(append nil (list :definition :common-lisp"
  ("source-diff: keyword arguments go on to diff"))
 ("diff-source diffs the wrong way round"
  "src/source-diff.lisp"
  "(values (apply #'diff base target"
  "(values (apply #'diff target base"
  ("source-patching: no space goes between a prefix and its object"
   "source-patching: a dot moves with the last element of a dotted list"
   "source-patching: part of a script keeps the rest of the text as it was"))
 ("a carriage return and a line feed count as one character of line end"
  "src/source-diff.lisp"
  "(char= (char string (1+ index)) #\\Linefeed)) 2)"
  "(char= (char string (1+ index)) #\\Linefeed)) 1)"
  ("source-rendering: lines end at a line feed, a carriage return or both, inline and side by side"))
 ("a carriage return alone is no line end"
  "src/source-diff.lisp"
  "          (t 1))))"
  "          (t 0))))"
  ("source-rendering: lines end at a line feed, a carriage return or both, inline and side by side"))
 ("ranges count columns from the start of the text"
  "src/source-diff.lisp"
  "(values (1+ low) (- offset (aref starts low)))"
  "(values (1+ low) offset)"
  ("source-changes: ranges count code points and lines end at a line feed, a carriage return or both"
   "source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-changes: the changed comment of a moved form is one change, with both sides"))
 ("old layout is text of the target"
  "src/source-diff.lisp"
  "(member kind '(:delete :move-from :unwrap :layout-old :space-old))"
  "(member kind '(:delete :move-from :unwrap :space-old))"
  ("source-patching: no edits give the base back, and a tree works as well as a text"
   "source-patching: the script diff-source makes gives the target text exactly"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("new layout is text of the base"
  "src/source-diff.lisp"
  "(member kind '(:insert :move-to :wrap :layout-new))"
  "(member kind '(:insert :move-to :wrap))"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-changes: an insert is listed for each stretch it adds"
   "source-rendering: side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"))
 ("empty text is put in the view"
  "src/source-diff.lisp"
  "(when (plusp (length text))"
  "(when t"
  ("source-patching: the script diff-source makes gives the target text exactly"
   "source-diff-properties: trials: patching with (diff-source a b) gives b exactly"
   "source-changes: each change is a kind, the ranges of both sides and a move number"))
 ("pieces of trivia are not checked"
  "src/source-diff.lisp"
  "(unless (and (consp piece) (consp (cdr piece)) (stringp (second piece)))"
  "(unless t"
  ("source-rendering: a tree that is not source signals a type error"))
 ("every change of trivia counts as layout"
  "src/source-diff.lisp"
  "(equal (others old) (others new))))"
  "t))"
  ("source-changes: with layout, changes of white space are listed too"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"
   "source-changes: the changed comment of a moved form is one change, with both sides"))
 ("a token goes on after a quote"
  "src/source-diff.lisp"
  "(member char '(#\\( #\\) #\\' #\\; #\\\" #\\` #\\,))"
  "(member char '(#\\( #\\)))"
  ("source-diff-properties: trials: what no change covers is the same text in both"
   "source-diff-properties: trials: patching with (diff-source a b) gives b exactly"
   "source-diff-properties: trials: with layout, the plain inline view holds both texts, and without, the target but for white space"))
 ("a token goes on after white space"
  "src/source-diff.lisp"
  "(member char '(#\\Space #\\Tab #\\Linefeed #\\Return #\\Page))"
  "nil"
  ("source-patching: no space goes between a prefix and its object"
   "source-patching: a dot moves with the last element of a dotted list"
   "source-patching: a space goes before a dot that would otherwise join the token before it"))
 ("each part of trivia is a change of its own each time it is shown"
  "src/source-diff.lisp"
  "(or (gethash (cons edit part) table)"
  "(or nil"
  ("source-changes: the changed comment of a moved form is one change, with both sides"))
 ("every change of trivia counts as a comment"
  "src/source-diff.lisp"
  "(list :trivia (if layout :layout :comment) edit)"
  "(list :trivia :comment edit)"
  ("source-changes: with layout, changes of white space are listed too"
   "source-changes: the changed comment of a moved form is one change, with both sides"
   "source-changes: each change is a kind, the ranges of both sides and a move number"))
 ("the old trivia shows in the target's mode"
  "src/source-diff.lisp"
  "(unless (eq mode :new)
                     (put (pieces-text old-core)"
  "(unless nil
                     (put (pieces-text old-core)"
  ("source-rendering: a moved form shows its old comment where it leaves, and its new comment and what lands in it where it lands"))
 ("the new trivia shows in the base's mode"
  "src/source-diff.lisp"
  "(unless (eq mode :old)
                     (put (pieces-text new-core)"
  "(unless nil
                     (put (pieces-text new-core)"
  ("source-rendering: a moved form shows its old comment where it leaves, and its new comment and what lands in it where it lands"))
 ("old layout shows as deleted"
  "src/source-diff.lisp"
  "(put (pieces-text old-pieces) (cons (make-style :layout-old change) styles) change)"
  "(put (pieces-text old-pieces) (cons (make-style :delete change) styles) change)"
  ("source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"
   "source-rendering: side by side, layout is marked on its own side when asked for"))
 ("no gaps are marked"
  "src/source-diff.lisp"
  "(push (make-segment \"\" (cons (make-style :layout-new nil) styles) :gap) *segments*))"
  "nil)"
  ("source-patching: a character after a backslash ends no token, so a space goes after it"
   "source-diff-properties: trials: part of a script patches to text that reads as the tree apply-edits makes"
   "source-patching: a space goes before a dot that would otherwise join the token before it"))
 ("no gap before the dot"
  "src/source-diff.lisp"
  "(when (and (eql index target-last) previous-target)"
  "(when nil"
  ("source-patching: a space goes before a dot that would otherwise join the token before it"))
 ("no gap between siblings"
  "src/source-diff.lisp"
  "(when (and target-p previous-target)
               (gap-mark styles))"
  "(progn)"
  ("source-diff-properties: trials: part of a script patches to text that reads as the tree apply-edits makes"
   "source-patching: a space goes between two neighbours that would run together"))
 ("no gap before the closing trivia"
  "src/source-diff.lisp"
  "(when previous-target
      (gap-mark styles))))"
  "nil))"
  ("source-patching: a character after a backslash ends no token, so a space goes after it"
   "source-diff-properties: trials: part of a script patches to text that reads as the tree apply-edits makes"
   "source-patching: the target's own text decides where a space goes, and one space is enough"))
 ("a dot that stays is deleted and inserted"
  "src/source-diff.lisp"
  "(cond ((and base-last (eql base-last target-last) (= index base-last))"
  "(cond ((and nil base-last (eql base-last target-last) (= index base-last))"
  ("source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"))
 ("a deleted dot counts as inserted"
  "src/source-diff.lisp"
  "(list :dot :delete)"
  "(list :dot :insert)"
  ("source-changes: a dot taken away is listed as a delete, and one put in as an insert"))
 ("the base's dot shows in the target's mode"
  "src/source-diff.lisp"
  "(let ((base-last (and dotted (not (eq mode :new))"
  "(let ((base-last (and dotted"
  ("source-diff-properties: trials: patching with (diff-source a b) gives b exactly"))
 ("a label that is not a string is not refused"
  "src/source-diff.lisp"
  "(unless (or (null label) (stringp label))"
  "(unless t"
  ("source-rendering: a tree that is not source signals a type error"))
 ("the text's closing trivia is left out"
  "src/source-diff.lisp"
  "(emit-items items styles change nil mode trivia)
       (funcall trivia :end mode))
      ((:list"
  "(emit-items items styles change nil mode trivia))
      ((:list"
  ("source-rendering: a tree that is not source signals a type error"
   "source-diff-properties: trials: definitions in another order give only moves and trivia edits"
   "source-patching: part of a script keeps the rest of the text as it was"))
 ("a vector opens with a parenthesis"
  "src/source-diff.lisp"
  "(put (or label \"(\") styles change)"
  "(put \"(\" styles change)"
  ("source-diff-properties: trials: part of a script patches to text that reads as the tree apply-edits makes"
   "source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("every move lands as move 0"
  "src/source-diff.lisp"
  "(setf (gethash edit numbers) (incf count))"
  "(setf (gethash edit numbers) 0)"
  ("source-rendering: side by side, two marks next to each other close and open in turn"
   "source-changes: the changed comment of a moved form is one change, with both sides"))
 ("an insert lands unmarked"
  "src/source-diff.lisp"
  "(emit-marked-tree edit (edit-tree edit) styles :insert edit)"
  "(emit-marked-tree edit (edit-tree edit) styles :layout-new edit)"
  ("source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"
   "source-rendering: side by side, blank lines and the shorter side are padded"
   "source-rendering: side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"))
 ("an opaque region loses its last line"
  "src/source-diff.lisp"
  "(push (subseq text start) lines)"
  "nil"
  ("source-rendering: a replaced region that can't be read is shown as a diff of its lines"
   "source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("a line diff puts inserted lines first"
  "src/source-diff.lisp"
  "(>= (aref table (1+ i) j) (aref table i (1+ j)))"
  "(> (aref table (1+ i) j) (aref table i (1+ j)))"
  ("source-rendering: a replaced region that can't be read is shown as a diff of its lines"
   "source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: a mark hugs what it marks, and the white space before a deleted form still shows"))
 ("a line diff shows the lines it keeps as deleted"
  "src/source-diff.lisp"
  "((eq kind :keep)
                        (put line styles change))"
  "((eq kind :keep)
                        (put line (cons (list :delete) styles) change))"
  ("source-rendering: a replaced region that can't be read is shown as a diff of its lines"
   "source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("the trivia before a replaced node is never shared"
  "src/source-diff.lisp"
  "(shared (equal before (getf (node-trivia new) :before)))"
  "(shared nil)"
  ("source-rendering: lines end at a line feed, a carriage return or both, inline and side by side"
   "source-rendering: side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"
   "source-changes: with layout, changes of white space are listed too"))
 ("opaque regions are never shown as a line diff"
  "src/source-diff.lisp"
  "(if (and (eq (node-kind old) :opaque) (eq (node-kind new) :opaque))"
  "(if nil"
  ("source-rendering: a replaced region that can't be read is shown as a diff of its lines"
   "source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("what replaces a child in the target's mode is unmarked"
  "src/source-diff.lisp"
  "(emit-marked-tree nil (edit-tree edit) styles :insert edit)"
  "(emit-marked-tree nil (edit-tree edit) styles :layout-new edit)"
  ("source-rendering: side by side, a move shows its number where it starts, with the changes inside it"))
 ("a deleted child is unmarked"
  "src/source-diff.lisp"
  "(:delete (list t nil (lambda () (emit-marked-occ child :old styles :delete edit))))"
  "(:delete (list t nil (lambda () (emit-marked-occ child :old styles :space-old edit))))"
  ("source-rendering: side by side, blank lines and the shorter side are padded"
   "source-rendering: side by side, two marks next to each other close and open in turn"
   "source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"))
 ("what lands in a node shows in the base's mode"
  "src/source-diff.lisp"
  "(unless (eq mode :old)
        (dolist (item (landing-items"
  "(unless nil
        (dolist (item (landing-items"
  ("source-rendering: a moved form shows its old comment where it leaves, and its new comment and what lands in it where it lands"))
 ("a node's new trivia is not shown"
  "src/source-diff.lisp"
  "(new (if edit (edit-tree edit) old)))"
  "(new old))"
  ("source-diff-properties: trials: definitions in another order give only moves and trivia edits"
   "source-patching: no edits give the base back, and a tree works as well as a text"
   "source-patching: the script diff-source makes gives the target text exactly"))
 ("shared trivia shows twice in the base"
  "src/source-diff.lisp"
  "((nil) (trivia :before mode))"
  "((nil t) (trivia :before mode))"
  ("source-changes: ranges count code points and lines end at a line feed, a carriage return or both"
   "source-rendering: side by side, lines the two share line up and tabs become spaces"
   "source-rendering: with context, the view is in hunks under a header of lines and counts"))
 ("shared trivia shows twice in the target"
  "src/source-diff.lisp"
  "((nil) (put (pieces-text (getf trivia :before)) styles change))"
  "((nil t) (put (pieces-text (getf trivia :before)) styles change))"
  ("source-patching: a dot moves with the last element of a dotted list"
   "source-patching: part of a script keeps the rest of the text as it was"
   "source-changes: ranges count code points and lines end at a line feed, a carriage return or both"))
 ("nothing lands inside an insert"
  "src/source-diff.lisp"
  "(dolist (item (landing-items (list :in insert path gap) styles))"
  "(dolist (item nil)"
  ("source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-changes: an insert is listed for each stretch it adds"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("an escaped last character is not inside a token"
  "src/source-diff.lisp"
  "(or (oddp slashes) (token-end-p (char recent (1- end)))))))"
  "(token-end-p (char recent (1- end))))))"
  ("source-patching: a character after a backslash ends no token, so a space goes after it"))
 ("a separator goes in before what no token goes on with"
  "src/source-diff.lisp"
  "(when (and next (inside-token-p) (token-end-p next))"
  "(when (and next (inside-token-p))"
  ("source-patching: no space goes between a prefix and its object"
   "source-patching: a dot moves with the last element of a dotted list"
   "source-patching: a space goes before a dot that would otherwise join the token before it"))
 ("a separator is part of no change"
  "src/source-diff.lisp"
  "(let ((separator (list :separator)))"
  "(let ((separator nil))"
  ("source-changes: a space put in between two neighbours is listed as layout"))
 ("a separator does not count as text of the target"
  "src/source-diff.lisp"
  "(setf recent \" \"))))"
  "nil)))"
  ("source-patching: the target's own text decides where a space goes, and one space is enough"
   "source-changes: a space put in between two neighbours is listed as layout"))
 ("text of the base counts as text the target ends with"
  "src/source-diff.lisp"
  "(when (in-target-p segment)
                        (let ((text (concatenate"
  "(when t
                        (let ((text (concatenate"
  ("source-patching: the target's own text decides where a space goes, and one space is enough"))
 ("every move gets the number of moves"
  "src/source-diff.lisp"
  "(setf (gethash edit numbers) (incf count))"
  "(incf count)"
  ("source-rendering: side by side, two marks next to each other close and open in turn"
   "source-changes: the changed comment of a moved form is one change, with both sides"
   "source-rendering: with layout, changes of white space are marked too"))
 ("a replaced root is not shown"
  "src/source-diff.lisp"
  "(if replacement
                (progn"
  "(if nil
                (progn"
  ("source-patching: a script that replaces the whole text gives the new text"))
 ("text of the base does not move on"
  "src/description.lisp"
  "(when in-base (incf base-at length))"
  "nil"
  ("source-changes: ranges count code points and lines end at a line feed, a carriage return or both"
   "source-rendering: with context, the view is in hunks under a header of lines and counts"
   "source-rendering: changes far apart make hunks of their own"))
 ("a separator counts as a comment"
  "src/description.lisp"
  "(t :layout)))"
  "(t :comment)))"
  ("source-changes: a space put in between two neighbours is listed as layout"
   "source-changes: a dot taken away is listed as a delete, and one put in as an insert"
   "source-changes: a delete is listed for each stretch it takes, without what moves out of it"))
 ("a dot counts as replaced"
  "src/description.lisp"
  "((:trivia :dot) (second key))"
  "(:trivia (second key)) (:dot :replace)"
  ("source-changes: a dot taken away is listed as a delete, and one put in as an insert"))
 ("stretches that touch are not merged"
  "src/description.lisp"
  "(if (and merged (= (cdr (first merged)) (car span)))"
  "(if nil"
  ("source-changes: a space put in between two neighbours is listed as layout"
   "source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-changes: an insert is listed for each stretch it adds"))
 ("text inside a move does not count for the move"
  "src/description.lisp"
  "when (member (style-kind style)"
  "when (and nil (style-kind style)"
  ("source-changes: the changed comment of a moved form is one change, with both sides"))
 ("layout is listed without being asked for"
  "src/text.lisp"
  "(:layout (when layout (add (first (change-base change)) (first (change-target change)))))"
  "(:layout (add (first (change-base change)) (first (change-target change))))"
  ("source-changes: a dot taken away is listed as a delete, and one put in as an insert"
   "source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-changes: an insert is listed for each stretch it adds"))
 ("a delete is listed as one change"
  "src/text.lisp"
  "(:delete (dolist (range (change-base change)) (add range nil)))"
  "(:delete (add (first (change-base change)) nil))"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"))
 ("an insert is listed as one change"
  "src/text.lisp"
  "(:insert (dolist (range (change-target change)) (add nil range)))"
  "(:insert (add nil (first (change-target change))))"
  ("source-changes: an insert is listed for each stretch it adds"))
 ("moves are listed without numbers"
  "src/text.lisp"
  ":group (change-group change) :level (change-level change)"
  ":group nil :level (change-level change)"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-changes: an insert is listed for each stretch it adds"
   "source-changes: the changed comment of a moved form is one change, with both sides"))
 ("old layout shows unasked"
  "src/text.lisp"
  "(t (return-from shown-styles :hidden))"
  "(t (push (cons :delete nil) shown))"
  ("source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"
   "source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"))
 ("new layout is marked unasked"
  "src/text.lisp"
  "(:layout-new (when (and layout (not (inside #'target-only-p)))"
  "(:layout-new (when (not (inside #'target-only-p))"
  ("source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"
   "source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("deleted text is green"
  "src/text.lisp"
  "((:delete) 31)"
  "((:delete) 32)"
  ("source-rendering: side by side, colour stands for the marks there too"
   "source-rendering: side by side, blank lines and the shorter side are padded"
   "source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"))
 ("a move's start mark has no space"
  "src/text.lisp"
  "(:move-from (format nil \"[<~A \" label))"
  "(:move-from (format nil \"[<~A\" label))"
  ("source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: side by side, two marks next to each other close and open in turn"
   "source-rendering: with layout, changes of white space are marked too"))
 ("colour is never reset"
  "src/text.lisp"
  "(format nil \"~C[0m\" (code-char 27))
      (ecase (car style)"
  "\"\"
      (ecase (car style)"
  ("source-rendering: side by side, colour stands for the marks there too"
   "source-rendering: side by side, blank lines and the shorter side are padded"
   "source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"))
 ("an insert closes with a brace alone"
  "src/text.lisp"
  "(:insert \"+}\")"
  "(:insert \"}\")"
  ("source-rendering: to a stream, it writes the view and returns nil"
   "source-rendering: a hunk that ends without a line end gets one"
   "source-rendering: side by side, lines the two share line up and tabs become spaces"))
 ("a last line without a line end is left out"
  "src/text.lisp"
  "(when line
      (push (nreverse line) lines))
    (nreverse lines)))"
  "(nreverse lines)))"
  ("source-rendering: to a stream, it writes the view and returns nil"
   "source-rendering: a hunk that ends without a line end gets one"
   "source-rendering: side by side, colour stands for the marks there too"))
 ("pieces after the first on a line start where the line starts"
  "src/text.lisp"
  "(when base-offset (incf base-offset length))"
  "nil"
  ("source-rendering: the header counts the lines of each side, and a side with none is at line 0, as in diff -u"))
 ("hunks have no context before"
  "src/text.lisp"
  "(let ((start (max 0 (- i context)))"
  "(let ((start (max 0 i))"
  ("source-rendering: with context, the view is in hunks under a header of lines and counts"
   "source-rendering: changes far apart make hunks of their own"
   "source-rendering: hunks whose context would touch are one"))
 ("hunks that touch are kept apart"
  "src/text.lisp"
  "(if (and hunks (<= start (cdr (first hunks))))"
  "(if (and hunks (< start (cdr (first hunks))))"
  ("source-rendering: hunks whose context would touch are one"
   "source-rendering: the header counts the lines of each side, and a side with none is at line 0, as in diff -u"))
 ("the header gives the target first"
  "src/text.lisp"
  "(header stream colour base-line base-count target-line target-count)"
  "(header stream colour target-line target-count base-line base-count)"
  ("source-rendering: the header counts the lines of each side, and a side with none is at line 0, as in diff -u"))
 ("a hunk counts one line too few"
  "src/text.lisp"
  "(values first (1+ (- (line-of starts (1- end)) first)))))"
  "(values first (- (line-of starts (1- end)) first))))"
  ("source-rendering: a hunk that ends without a line end gets one"
   "source-rendering: with context, the view is in hunks under a header of lines and counts"
   "source-rendering: changes far apart make hunks of their own"))
 ("a hunk counts its end as a line"
  "src/text.lisp"
  "(line-of starts (1- end))"
  "(line-of starts end)"
  ("source-rendering: with context, the view is in hunks under a header of lines and counts"
   "source-rendering: changes far apart make hunks of their own"
   "source-rendering: hunks whose context would touch are one"))
 ("a side with no text in a hunk starts at line 1"
  "src/text.lisp"
  "(values 0 0)))))"
  "(values 1 0)))))"
  ("source-rendering: the header counts the lines of each side, and a side with none is at line 0, as in diff -u"))
 ("a hunk without a line end gets none"
  "src/text.lisp"
  "(when (and context (zerop (line-end-at last (1- (length last)))))"
  "(when nil"
  ("source-rendering: a hunk that ends without a line end gets one"
   "source-rendering: the header counts the lines of each side, and a side with none is at line 0, as in diff -u"))
 ("colour goes on over line ends"
  "src/text.lisp"
  "(when (member (char text i) '(#\\Linefeed #\\Return))"
  "(when nil"
  ("source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"))
 ("every move is tagged 0 in colour"
  "src/text.lisp"
  "(format stream \"<~D>\" (cdr style))"
  "(format stream \"<~D>\" 0)"
  ("source-rendering: with colour, ANSI colours stand for the marks, and stop at line ends"))
 ("plain marks are not closed"
  "src/text.lisp"
  "do (let ((style (pop open)))
                     (unless colour"
  "do (let ((style (pop open)))
                     (when colour"
  ("source-rendering: to a stream, it writes the view and returns nil"
   "source-rendering: a hunk that ends without a line end gets one"
   "source-rendering: with context, the view is in hunks under a header of lines and counts"))
 ("the colour is written again for each piece"
  "src/text.lisp"
  "(unless (equal code current)"
  "(progn"
  ("source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"
   "source-rendering: with colour, ANSI colours stand for the marks, and stop at line ends"))
 ("a line end alone takes its own styles"
  "src/text.lisp"
  "(when (every (lambda (char) (member char '(#\\Linefeed #\\Return))) text)"
  "(when nil"
  ("source-rendering: layout inside a mark of its own side is plain text of that mark"))
 ("tabs stop every 4 columns"
  "src/text.lisp"
  "until (zerop (mod column 8))))"
  "until (zerop (mod column 4))))"
  ("source-rendering: side by side, lines the two share line up and tabs become spaces"))
 ("a move's number shows on every piece"
  "src/text.lisp"
  "(when (and (cdr style) (not (member style open :test #'equal)))"
  "(when (cdr style)"
  ("source-rendering: side by side, a move shows its number where it starts, with the changes inside it"))
 ("marks left open at the end of a line are not closed"
  "src/text.lisp"
  "(unless colour
        (loop while open
              do (loop for char across (close-mark (pop open) nil) do (add char nil)))))"
  "nil)"
  ("source-rendering: side by side, lines the two share line up and tabs become spaces"
   "source-rendering: side by side, blank lines and the shorter side are padded"
   "source-rendering: lines end at a line feed, a carriage return or both, inline and side by side"))
 ("columns are not padded"
  "src/text.lisp"
  "(loop repeat (- width (length cells)) do (write-char #\\Space stream))))"
  "nil))"
  ("source-rendering: side by side, colour stands for the marks there too"
   "source-rendering: side by side, lines the two share line up and tabs become spaces"
   "source-rendering: side by side, blank lines and the shorter side are padded"))
 ("colour is not reset at the end of a column"
  "src/text.lisp"
  "(when (and colour current)"
  "(when nil"
  ("source-rendering: side by side, a move shows its number where it starts, with the changes inside it"))
 ("a blank line has no row"
  "src/text.lisp"
  "(if (null cells)
      (list '())"
  "(if (null cells)
      nil"
  ("source-rendering: side by side, blank lines and the shorter side are padded"))
 ("own layout is always marked side by side"
  "src/text.lisp"
  "unless (and (member (car style) own) (not layout))"
  "unless (and nil (member (car style) own) (not layout))"
  ("source-rendering: side by side, blank lines and the shorter side are padded"
   "source-rendering: side by side, two marks next to each other close and open in turn"
   "source-rendering: side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"))
 ("lines that differ are not joined in one run"
  "src/text.lisp"
  "(loop while (and merged (some #'second (first merged)))
                                    append (pop merged))"
  "(pop merged)"
  ("source-rendering: side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"
   "source-rendering: side by side, the base is on the left and the target on the right"
   "source-rendering: side by side, long lines wrap within their column"))
 ("the target's line is taken from the base"
  "src/text.lisp"
  ":target-line (line-of target-starts (or (start #'fourth) 0))"
  ":target-line (line-of target-starts (or (start #'third) 0))"
  ("source-rendering: side by side, a run of changed lines shows the lines of each side in turn, and a hunk starts at the lines of each"))
 ("each column is half the width"
  "src/text.lisp"
  "(column (max 1 (floor (- width 3) 2)))"
  "(column (max 1 (floor width 2)))"
  ("source-rendering: side by side, colour stands for the marks there too"
   "source-rendering: side by side, lines the two share line up and tabs become spaces"
   "source-rendering: side by side, blank lines and the shorter side are padded"))
 ("the columns are parted by a bar without a space after it"
  "src/text.lisp"
  "(write-string \" | \" stream)"
  "(write-string \" |\" stream)"
  ("source-rendering: side by side, colour stands for the marks there too"
   "source-rendering: side by side, lines the two share line up and tabs become spaces"
   "source-rendering: side by side, blank lines and the shorter side are padded"))
 ("render-source-diff takes any style"
  "src/text.lisp"
  "(unless (member style '(:inline :side-by-side))"
  "(unless t"
  ("source-rendering: render-source-diff checks its arguments"))
 ("render-source-diff takes any width"
  "src/text.lisp"
  "(unless (typep width '(integer 5))"
  "(unless (typep width 'integer)"
  ("source-rendering: render-source-diff checks its arguments"))
 ("render-source-diff takes a negative context"
  "src/text.lisp"
  "(unless (typep context '(or null (integer 0)))"
  "(unless (typep context '(or null integer))"
  ("source-rendering: render-source-diff checks its arguments"))
 ("render-source-diff returns a string when it writes to a stream"
  "src/text.lisp"
  "(progn (render stream) nil)"
  "(progn (render stream) \"\")"
  ("source-rendering: to a stream, it writes the view and returns nil"))
 ("marks open inside out"
  "src/text.lisp"
  "collect (list (part-text part) (reverse shown)"
  "collect (list (part-text part) shown"
  ("source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: a moved form shows its old comment where it leaves, and its new comment and what lands in it where it lands"
   "source-rendering: layout inside a mark of its own side is plain text of that mark"))
 ("random-source-pair never edits"
  "tests/generators/source.lisp"
  "(dotimes (i (rng-below rng 5))"
  "(dotimes (i 0)"
  ("source-pair-generator: random-source-pair gives two descriptions of source, the second most often edited"))
 ("random-source-pair forgets standard"
  "tests/generators/source.lisp"
  "(setf target (mutate rng target standard))"
  "(setf target (mutate rng target nil))"
  ("source-pair-generator: with standard, the target's top-level forms are what cl:read reads"))
 ("deleted forms' white space is text of the target"
  "src/source-diff.lisp"
  "(member kind '(:delete :move-from :unwrap :layout-old :space-old))"
  "(member kind '(:delete :move-from :unwrap :layout-old))"
  ("source-changes: a dot taken away is listed as a delete, and one put in as an insert"
   "source-rendering: side by side, layout is marked on its own side when asked for"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("every piece counts as leading white space"
  "src/source-diff.lisp"
  "while (and (consp piece) (eq (first piece) :whitespace))"
  "while (consp piece)"
  ("source-changes: with layout, changes of white space are listed too"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"
   "source-changes: the changed comment of a moved form is one change, with both sides"))
 ("no piece counts as trailing white space"
  "src/source-diff.lisp"
  "(leading-count (reverse pieces)))"
  "0)"
  ("source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("white space put outside a mark is part of no change"
  "src/source-diff.lisp"
  "(let ((change (list :space)))
    (put (pieces-text pieces)"
  "(let ((change nil))
    (put (pieces-text pieces)"
  ("source-changes: with layout, changes of white space are listed too"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("the leading white space of trivia is not skipped"
  "src/source-diff.lisp"
  "(when skip-leading
      (setf old-pieces"
  "(when nil
      (setf old-pieces"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-diff-properties: trials: without layout, no mark starts with white space"
   "source-diff-properties: trials: every range's lines and columns agree with its offsets"))
 ("the pieces both sides start with are not shown"
  "src/source-diff.lisp"
  "(put (pieces-text (subseq old-pieces 0 head)) styles nil)"
  "nil"
  ("source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("the pieces both sides end with are not shown"
  "src/source-diff.lisp"
  "(put (pieces-text (last old-rest tail)) styles nil)"
  "nil"
  ("source-patching: the script diff-source makes gives the target text exactly"
   "source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-changes: the changed comment of a moved form is one change, with both sides"))
 ("no piece counts as shared at the start"
  "src/source-diff.lisp"
  "(head (or (mismatch old-pieces new-pieces :test #'equal) 0))"
  "(head 0)"
  ("source-changes: with layout, changes of white space are listed too"
   "source-rendering: with layout, changes of white space are marked too"))
 ("no piece counts as shared at the end"
  "src/source-diff.lisp"
  "(tail (loop for a in (reverse old-rest)"
  "(tail (loop for a in nil"
  ("source-changes: with layout, changes of white space are listed too"
   "source-rendering: with layout, changes of white space are marked too"))
 ("white space at the start of a changed comment stays inside its mark"
  "src/source-diff.lisp"
  "(let* ((lead (leading-count pieces))"
  "(let* ((lead 0)"
  ("source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: the header counts the lines of each side, and a side with none is at line 0, as in diff -u"))
 ("white space at the end of a changed comment stays inside its mark"
  "src/source-diff.lisp"
  "(trail (min (trailing-count pieces) (- (length pieces) lead))))"
  "(trail 0))"
  ("source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("the old lead of a changed comment shows as new layout"
  "src/source-diff.lisp"
  "(put-space old-lead styles :layout-old))"
  "(put-space old-lead styles :layout-new))"
  ("source-patching: no edits give the base back, and a tree works as well as a text"
   "source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("a marked node keeps its leading white space inside the mark"
  "src/source-diff.lisp"
  "(put-space (subseq pieces 0 (leading-count pieces)) styles (if (eq mode :new) :layout-new :space-old))
    (emit-occ occ mode (cons (make-style kind edit) styles)
              edit :leading)))"
  "(emit-occ occ mode (cons (make-style kind edit) styles)
              edit)))"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-diff-properties: trials: without layout, no mark starts with white space"
   "source-changes: an insert is listed for each stretch it adds"))
 ("a deleted form's white space is hidden"
  "src/source-diff.lisp"
  "(if (eq mode :new) :layout-new :space-old)"
  "(if (eq mode :new) :layout-new :layout-old)"
  ("source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"
   "source-rendering: with colour, ANSI colours stand for the marks, and stop at line ends"
   "source-rendering: the inline view marks deletions, insertions and the two ends of a move"))
 ("an inserted tree keeps its leading white space inside the mark"
  "src/source-diff.lisp"
  "(put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
    (emit-tree insert node '() (cons (make-style kind edit) styles) edit :leading)))"
  "(emit-tree insert node '() (cons (make-style kind edit) styles) edit)))"
  ("source-changes: a dot taken away is listed as a delete, and one put in as an insert"
   "source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"
   "source-diff-properties: trials: without layout, no mark starts with white space"))
 ("emit-tree shows the leading white space twice"
  "src/source-diff.lisp"
  "(:leading (let ((pieces (getf trivia :before)))
                  (put (pieces-text (nthcdr (leading-count pieces) pieces)) styles change))))"
  "(:leading (put (pieces-text (getf trivia :before)) styles change)))"
  ("source-patching: a space goes before a dot that would otherwise join the token before it"
   "source-changes: a dot taken away is listed as a delete, and one put in as an insert"
   "source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"))
 ("emit-occ shows the leading white space twice"
  "src/source-diff.lisp"
  "(:leading (put-trivia :before old new edit mode styles change t)))"
  "(:leading (put-trivia :before old new edit mode styles change nil)))"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-diff-properties: trials: without layout, no mark starts with white space"
   "source-diff-properties: trials: every range's lines and columns agree with its offsets"))
 ("the new lead of a replace is hidden"
  "src/source-diff.lisp"
  "(put-space (subseq new-before 0 (leading-count new-before)) styles :layout-new)"
  "(put-space (subseq new-before 0 (leading-count new-before)) styles :layout-old)"
  ("source-diff-properties: trials: every range's lines and columns agree with its offsets"
   "source-rendering: with layout, the white space that comes and goes is marked, inside the mark next to it"
   "source-diff-properties: trials: what no change covers is the same text in both"))
 ("an opaque replace keeps its lead in the line diff"
  "src/source-diff.lisp"
  "(subseq (node-text node) (length (pieces-text lead))))))"
  "(node-text node))))"
  ("source-rendering: a replaced region that can't be read is shown as a diff of its lines"
   "source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("a deleted last line never shares its place"
  "src/source-diff.lisp"
  "((and (eq kind :delete) (eq (first next) :insert) (plusp (length line))"
  "((and nil (eq kind :delete) (eq (first next) :insert) (plusp (length line))"
  ("source-rendering: a mark hugs what it marks, and the white space before a deleted form still shows"))
 ("the line that shares a deleted line's place shows twice"
  "src/source-diff.lisp"
  "(pop (cdr tail)))"
  "nil)"
  ("source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: a mark hugs what it marks, and the white space before a deleted form still shows"))
 ("a line's white space stays inside its mark"
  "src/source-diff.lisp"
  "(or (position-if-not (lambda (char) (member char '(#\\Space #\\Tab #\\Page))) line)"
  "(or (position-if-not (lambda (char) (declare (ignore char)) t) line)"
  ("source-rendering: a replaced region that can't be read is shown as a diff of its lines"
   "source-rendering: a line diff of opaque regions shows lines added or taken at the end"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("a deleted line's white space is hidden"
  "src/source-diff.lisp"
  "(space (subseq line 0 (lead line)) :space-old)"
  "(space (subseq line 0 (lead line)) :layout-old)"
  ("source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("old layout inside a mark of the base is hidden"
  "src/text.lisp"
  "(:layout-old (cond ((inside #'base-only-p))"
  "(:layout-old (cond ((and nil (inside #'base-only-p)))"
  ("source-rendering: layout inside a mark of its own side is plain text of that mark"))
 ("a deleted form's white space is marked unasked"
  "src/text.lisp"
  "(:space-old (when (and layout (not (inside #'base-only-p)))"
  "(:space-old (when (not (inside #'base-only-p))"
  ("source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"
   "source-diff-properties: trials: without layout, no mark starts with white space"
   "source-rendering: white space after a changed comment, and before a deleted line, is outside the marks too"))
 ("a deleted form's white space is marked again inside a mark"
  "src/text.lisp"
  "(:space-old (when (and layout (not (inside #'base-only-p)))"
  "(:space-old (when layout"
  ("source-rendering: layout inside a mark of its own side is plain text of that mark"))
 ("new layout is marked again inside a mark"
  "src/text.lisp"
  "(:layout-new (when (and layout (not (inside #'target-only-p)))"
  "(:layout-new (when layout"
  ("source-rendering: layout inside a mark of its own side is plain text of that mark"))
 ("side by side, a deleted form's white space is marked unasked"
  "src/text.lisp"
  "'(:layout-old :space-old)"
  "'(:layout-old)"
  ("source-rendering: side by side, a move shows its number where it starts, with the changes inside it"))
 ("a deleted dot's white space is hidden"
  "src/source-diff.lisp"
  "styles :space-old)
                              (put (pieces-text (nthcdr"
  "styles :layout-old)
                              (put (pieces-text (nthcdr"
  ("source-rendering: a dot that stays shows once, and one that moves is deleted and inserted"))
 ("an inserted dot's white space is hidden"
  "src/source-diff.lisp"
  "styles :layout-new)
                              (put (pieces-text (nthcdr"
  "styles :layout-old)
                              (put (pieces-text (nthcdr"
  ("source-diff-properties: trials: patching with (diff-source a b) gives b exactly"
   "source-diff-properties: trials: with layout, the plain inline view holds both texts, and without, the target but for white space"))
 ("the test of hugging marks passes a mark that starts with white space"
  "tests/source-diff.lisp"
  "(not (space-char-p (char view (+ i 2)))))"
  "t)"
  ("source-diff-properties: the test of marks that hug tells them from marks that start with white space"))
 ("without-space keeps the white space"
  "tests/source-diff.lisp"
  "(remove-if #'space-char-p text))"
  "text)"
  ("source-diff-properties: trials: with layout, the plain inline view holds both texts, and without, the target but for white space"))
 ;;; The git command.
 ("the old side of git difftool's form is labelled as the new"
  "src/git.lisp"
  "(labelled \"\" old-file old-file)"
  "(labelled \"\" new-file new-file)"
  ("git-command: git difftool's two words: the file names and the source diff"))
 ("the first line names the old path twice"
  "src/git.lisp"
  "(format stream \"diff --git a/~A b/~A~%\" path new-path)"
  "(format stream \"diff --git a/~A b/~A~%\" path path)"
  ("git-command: git's nine words, for a rename: the new path, and git's own header lines as given"))
 ("hashes are not shortened"
  "src/git.lisp"
  "(subseq hex 0 (min 7 (length hex)))"
  "hex"
  ("git-command: git's seven words: the header of a changed path, as git writes it"))
 ("a missing hash is shown as a dot"
  "src/git.lisp"
  "(if (string= hex \".\")"
  "(if nil"
  ("git-command: an added path: its mode, and /dev/null for the old side"
   "git-command: a deleted path: its mode, and /dev/null for the new side"))
 ("an added path's mode line is left out"
  "src/git.lisp"
  "(format stream \"new file mode ~A~%\" new-mode)"
  "nil"
  ("git-command: an added path: its mode, and /dev/null for the old side"))
 ("a deleted path's mode line is left out"
  "src/git.lisp"
  "(format stream \"deleted file mode ~A~%\" old-mode)"
  "nil"
  ("git-command: a deleted path: its mode, and /dev/null for the new side"))
 ("a change of mode is not shown"
  "src/git.lisp"
  "((string/= old-mode new-mode)"
  "(nil"
  ("git-command: a change of mode alone: both modes and nothing else"
   "git-command: a change of contents and mode: both modes, and the index line without a mode"))
 ("the index line is written for the same hashes"
  "src/git.lisp"
  "(unless (string= old-hex new-hex)"
  "(progn"
  ("git-command: a change of mode alone: both modes and nothing else"
   "git-command: the same contents and mode: the first line alone"))
 ("the index line gives a mode when the modes differ"
  "src/git.lisp"
  "(and (string= old-mode new-mode) (string/= old-mode \".\"))"
  "(string/= old-mode \".\")"
  ("git-command: a change of contents and mode: both modes, and the index line without a mode"))
 ("the same contents get file names and a diff"
  "src/git.lisp"
  "(cond ((equalp old-octets new-octets))"
  "(cond ((equalp old-octets \"\"))"
  ("git-command: the same contents and mode: the first line alone"
))
 ("git's header lines are not written"
  "src/git.lisp"
  "(write-string header stream)"
  "nil"
  ("git-command: git's nine words, for a rename: the new path, and git's own header lines as given"
   "git-command: git's header lines get a line feed when they end without one"))
 ("git's header lines always get a line feed"
  "src/git.lisp"
  "(unless (and (plusp (length header))"
  "(unless (and nil"
  ("git-command: git's nine words, for a rename: the new path, and git's own header lines as given"))
 ("git's header lines never get a line feed"
  "src/git.lisp"
  "(char= (char header (1- (length header))) #\\Linefeed))"
  "t)"
  ("git-command: git's header lines get a line feed when they end without one"))
 ("an unmerged path gets another line"
  "src/git.lisp"
  "\"* Unmerged path ~A~%\""
  "\"Unmerged path ~A~%\""
  ("git-command: an unmerged path, one word: the line git writes for it"))
 ("/dev/null is labelled as a file"
  "src/git.lisp"
  "(if (dev-null-p file) \"/dev/null\" (concatenate '(vector character) prefix name))"
  "(concatenate '(vector character) prefix name)"
  ("git-command: a deleted path: its mode, and /dev/null for the new side"
   "git-command: an added path: its mode, and /dev/null for the old side"))
 ("/dev/null reads as an x"
  "src/git.lisp"
  "(make-array 0 :element-type '(unsigned-byte 8))"
  "(make-array 1 :element-type '(unsigned-byte 8) :initial-element 120)"
  ("git-command: /dev/null names a side that does not exist in git difftool's form too"
   "git-command: an added path: its mode, and /dev/null for the old side"))
 ("the path parser is not used"
  "src/git.lisp"
  "(with-open-file (in (funcall path-parser file)"
  "(with-open-file (in (pathname file)"
  ("git-command: the file names go through the path parser"))
 ("the default stream is standard error"
  "src/git.lisp"
  "(defun git-diff (words &key (stream *standard-output*)"
  "(defun git-diff (words &key (stream *error-output*)"
  ("git-command: it writes to *standard-output* when no stream is given"))
 ("a file is decoded octet by octet, not as UTF-8"
  "src/git.lisp"
  "(new (handler-case (decode-utf-8 new-octets)"
  "(new (handler-case (octets-as-text new-octets)"
  ("git-command: a file of non-ASCII UTF-8 is diffed as source"))
 ;;; Its fallbacks.
 ("no file is binary"
  "src/git.lisp"
  "(defun binary-p (octets)
  (find 0"
  "(defun binary-p (octets)
  (find 256"
  ("git-fallbacks: a binary file: git's line, and a fallback for the reason :binary"
   "git-fallbacks: only a NUL in the first 8000 octets makes a file binary"))
 ("a NUL anywhere makes a file binary"
  "src/git.lisp"
  "(find 0 octets :end (min +binary-window+ (length octets)))"
  "(find 0 octets)"
  ("git-fallbacks: only a NUL in the first 8000 octets makes a file binary"))
 ("a binary file signals no fallback"
  "src/git.lisp"
  "(signal 'diff-fallback :reason :binary :from :common-lisp :to :binary)
           (format stream \"Binary files"
  "nil
           (format stream \"Binary files"
  ("git-fallbacks: a binary file: git's line, and a fallback for the reason :binary"
   "git-fallbacks: only a NUL in the first 8000 octets makes a file binary"))
 ("a file that is not UTF-8 signals no fallback"
  "src/git.lisp"
  "(signal 'diff-fallback :reason :not-utf-8 :from :common-lisp :to :lines)
                   (format stream \"Not UTF-8"
  "nil
                   (format stream \"Not UTF-8"
  ("git-fallbacks: a file that is not UTF-8: a note, a diff of lines, each octet one character"))
 ("a file that is not UTF-8 gets no note"
  "src/git.lisp"
  "(format stream \"Not UTF-8, so this compares lines.~%\")"
  "nil"
  ("git-fallbacks: a file that is not UTF-8: a note, a diff of lines, each octet one character"))
 ("octets past 127 are dropped from a file that is not UTF-8"
  "src/git.lisp"
  "(map '(vector character) #'code-char octets)"
  "(map '(vector character) #'code-char (remove-if (lambda (octet) (> octet 127)) octets))"
  ("git-fallbacks: a file that is not UTF-8: a note, a diff of lines, each octet one character"))
 ("a failed structural diff signals no fallback"
  "src/git.lisp"
  "(signal 'diff-fallback :reason :error :from :common-lisp :to :lines)
                          (format stream \"The structural diff failed"
  "nil
                          (format stream \"The structural diff failed"
  ("git-fallbacks: a structural diff that fails: a note naming the error, and a diff of lines"))
 ("a failed structural diff gets no note"
  "src/git.lisp"
  "(format stream \"The structural diff failed (~(~A~)), so this compares lines.~%\""
  "(format nil \"The structural diff failed (~(~A~)), so this compares lines.~%\""
  ("git-fallbacks: a structural diff that fails: a note naming the error, and a diff of lines"
   "git-line-diff: lines in common are kept, the others deleted and inserted"))
 ("a change of white space alone shows nothing"
  "src/git.lisp"
  "(format stream \"Only white space changed.~%\")"
  "nil"
  ("git-fallbacks: a change of white space alone: one line that says so, unless --layout"))
 ;;; The diff of lines.
 ("lines in common are not kept"
  "src/merge.lisp"
  "(string= (aref xs (+ head i)) (aref ys (+ head j))))
                            (push (list :keep"
  "nil)
                            (push (list :keep"
  ("git-line-diff: lines in common are kept, the others deleted and inserted"))
 ("the lines a diff of lines keeps are marked as deleted"
  "src/git.lisp"
  "(ecase kind (:keep \" \") (:delete \"-\") (:insert \"+\"))"
  "(ecase kind (:keep \"-\") (:delete \"-\") (:insert \"+\"))"
  ("git-line-diff: lines in common are kept, the others deleted and inserted"
   "git-fallbacks: a structural diff that fails: a note naming the error, and a diff of lines"))
 ("lines lose their line feed"
  "src/merge.lisp"
  "(push (subseq text start (1+ index)) lines)"
  "(push (subseq text start index) lines)"
  ("git-line-diff: a last line without a line feed differs from one with it"))
 ("a last line without a line feed is dropped"
  "src/merge.lisp"
  "(when (< start (length text))
      (push (subseq text start) lines))"
  "nil"
  ("git-line-diff: a last line without a line feed differs from one with it"
   "git-line-diff: changes further apart than twice the context are in hunks of their own"))
 ("a line without a line feed gets no note"
  "src/git.lisp"
  "(format stream \"\\\\ No newline at end of file~%\")"
  "nil"
  ("git-line-diff: a last line without a line feed differs from one with it"))
 ("the common tail is not kept"
  "src/merge.lisp"
  "(string= (aref xs (- n k 1)) (aref ys (- m k 1))))"
  "nil)"
  ("git-line-diff: the lines both texts start and end with stay out of the table"))
 ("the common head is not kept"
  "src/merge.lisp"
  "(head (or (mismatch xs ys :test #'string=) n))"
  "(head 0)"
  ("git-line-diff: the lines both texts start and end with stay out of the table"))
 ("the table has no limit"
  "src/merge.lisp"
  "(if (> (* (1+ n1) (1+ m1)) +line-diff-cells+)"
  "(if nil"
  ("git-line-diff: past the size of its table, the lines that differ are deleted and inserted whole"))
 ("changes close together get hunks of their own"
  "src/git.lisp"
  "(if (and hunks (<= start (cdr (first hunks))))"
  "(if nil"
  ("git-line-diff: changes as close as twice the context share a hunk"))
 ("changes far apart share a hunk"
  "src/git.lisp"
  "(if (and hunks (<= start (cdr (first hunks))))"
  "(if hunks"
  ("git-line-diff: changes further apart than twice the context are in hunks of their own"))
 ("the context of the diff of lines is one line less"
  "src/git.lisp"
  "(let ((start (max 0 (- k context)))"
  "(let ((start (max 0 (- k (1- context))))"
  ("git-line-diff: changes further apart than twice the context are in hunks of their own"))
 ("the context after a change in the diff of lines is one line less"
  "src/git.lisp"
  "(end (min count (+ k context 1))))"
  "(end (min count (+ k context))))"
  ("git-line-diff: changes further apart than twice the context are in hunks of their own"
   "git-line-diff: --context sets the lines around a change"))
 ("a side with no lines in a hunk starts at the line after the one before"
  "src/git.lisp"
  "when index return (1+ index)
                               finally (return 0)"
  "when index return (+ 2 index)
                               finally (return 0)"
  ("git-line-diff: a side with no lines in a hunk starts at the line before it"))
 ("a side with no lines at all starts at line 1"
  "src/git.lisp"
  "finally (return 0)"
  "finally (return 1)"
  ("git-line-diff: a side with no lines in a hunk starts at the line before it"))
 ("hunks of the diff of lines count from 0"
  "src/git.lisp"
  "(if first
                         (1+ first)"
  "(if first
                         first"
  ("git-line-diff: lines in common are kept, the others deleted and inserted"))
 ;;; The options.
 ("--side-by-side is ignored"
  "src/git.lisp"
  "(set-option :style :side-by-side)"
  "(set-option :style :inline)"
  ("git-options: --side-by-side, --width and --colour reach the source diff"))
 ("--colour is ignored"
  "src/git.lisp"
  "(set-option :colour t)"
  "(set-option :colour nil)"
  ("git-options: --side-by-side, --width and --colour reach the source diff"))
 ("--layout is ignored"
  "src/git.lisp"
  "(set-option :layout t)"
  "(set-option :layout nil)"
  ("git-fallbacks: a change of white space alone: one line that says so, unless --layout"))
 ("--width is not passed on"
  "src/git.lisp"
  ":width (getf options :width))))"
  ":width 160)))"
  ("git-options: --side-by-side, --width and --colour reach the source diff"))
 ("--context is not passed on"
  "src/git.lisp"
  ":context (getf options :context)"
  ":context 3"
  ("git-options: --context reaches the source diff"))
 ("--help is not an option"
  "src/git.lisp"
  "((string= word \"--help\") (set-option :help t))"
  ""
  ("git-options: --help shows the usage and returns 0"))
 ("--help writes nothing"
  "src/git.lisp"
  "(write-string *usage* stream)
          (return-from git-diff 0)"
  "(return-from git-diff 0)"
  ("git-options: --help shows the usage and returns 0"))
 ("-- does not end the options"
  "src/git.lisp"
  "((string= word \"--\") (pop words) (return))
                ((string= word \"--inline\")"
  "((string= word \"--inline\")"
  ("git-options: -- ends the options, so a file may be named like one"))
 ;;; Mistakes.
 ("an unknown option is taken as a word"
  "src/git.lisp"
  "(usage-problem \"There is no option ~A.\" word))"
  "(return))"
  ("git-mistakes: an option that doesn't exist"))
 ("a number needs no digits"
  "src/git.lisp"
  "(every #'digit-char-p word)
                    (plusp (length word))"
  "(every #'digit-char-p word)"
  ("git-mistakes: an option that needs a number and has none"))
 ("a width of 1 is allowed"
  "src/git.lisp"
  "(when (< (getf options :width) 5)"
  "(when (< (getf options :width) 1)"
  ("git-mistakes: an option that needs a number and has none"))
 ("a count of words git never passes is taken as git's"
  "src/git.lisp"
  "((7 9)"
  "((3 7 8 9)"
  ("git-mistakes: a count of words git never passes"))
 ("a mistake gives status 1"
  "src/git.lisp"
  "(format error-stream \"~%~A\" *usage*))
      2)))"
  "(format error-stream \"~%~A\" *usage*))
      1)))"
  ("git-mistakes: a count of words git never passes"
   "git-mistakes: a file that can't be read: its name, without the usage, and status 2"))
 ("a mistake shows no usage"
  "src/git.lisp"
  "(when (command-problem-usage problem)
        (format error-stream \"~%~A\" *usage*))"
  "(when nil
        (format error-stream \"~%~A\" *usage*))"
  ("git-mistakes: a mistake in the words shows the usage after it"))
 ("a file that can't be read shows the usage"
  "src/git.lisp"
  "(error 'command-problem
                 :message"
  "(error 'command-problem :usage t
                 :message"
  ("git-mistakes: a file that can't be read: its name, without the usage, and status 2"))
 ("the new file is named with two spaces"
  "src/git.lisp"
  "(format stream \"--- ~A~%+++ ~A~%\" old-label new-label)"
  "(format stream \"--- ~A~%+++  ~A~%\" old-label new-label)"
  ("git-command: git difftool's two words: the file names and the source diff"
   "git-trials: for pairs of texts from the generator, git difftool's form shows the source diff"))

 ;;; Three-way merge.
 ("take-ours finds take-theirs"
  "src/merge.lisp"
  "(find-restart 'take-ours condition)"
  "(find-restart 'take-theirs condition)"
  ("merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-theirs finds take-base"
  "src/merge.lisp"
  "(find-restart 'take-theirs condition)"
  "(find-restart 'take-base condition)"
  ("merge-source: new layout that comes with an insert goes with it when the insert is not taken"
   "merge-source: a handler of merge-conflict sees each conflict and may resolve it"))
 ("take-base finds take-ours"
  "src/merge.lisp"
  "(find-restart 'take-base condition)"
  "(find-restart 'take-ours condition)"
  ("merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-both ignores first"
  "src/merge.lisp"
  "(invoke-restart restart first)"
  "(invoke-restart restart :ours)"
  ("merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("same-tree-p ignores trivia"
  "src/merge.lisp"
  "(equal (node-trivia a) (node-trivia b))"
  "t"
  ("merge-source: the same form landed with different layout on each side conflicts"))
 ("same-tree-p ignores labels"
  "src/merge.lisp"
  "(label-equal (node-label a) (node-label b))"
  "t"
  ("merge-scripts: two edits of one node conflict, and the base stays there"
   "merge-scripts: two different landings in one gap conflict as :same-gap"
   "merge-scripts: an edit under a node its own side moves goes with the move only when the other side deletes above it"
   "merge-scripts: take-ours, take-theirs and take-base resolve a conflict"
   "merge-scripts: take-both lands ours first, or theirs first when asked"
   "merge-scripts: take-both is offered only for a conflict of kind :same-gap"
   "merge-scripts: take-both refuses a side that is neither :ours nor :theirs"
   "merge-trees: a conflict keeps the base there and is returned"
   "merge-source: a form moved and changed on one side, and changed on the other, conflicts where it moved"
   "merge-source: a conflict is written with git's markers on lines of their own"
   "merge-source: the :diff3 style shows the base's lines too"
   "merge-source: the labels and the length of the markers can be set, and an empty label leaves a bare marker"
   "merge-source: two changes to opaque text merge by lines when they touch lines apart"
   "merge-source: two changes to one line of opaque text conflict"
   "git-merge: a conflict is written with git's markers and the labels, with status 1"
   "git-merge: the labels default, and %S, %X and %Y as git before 2.44 leaves them count as not given"
   "git-merge: --diff3 and the marker size"))
 ("same-edit-p ignores paths"
  "src/merge.lisp"
  "(equal (edit-path a) (edit-path b))
       (let ((ta"
  "t
       (let ((ta"
  ("merge-scripts: different moves into an insert both sides made conflict, and the insert is taken"
   "merge-properties: trials: edits that share no node merge without conflict, as if made together"
   "merge-properties: trials: source edits that share no node merge as if made together, text and all"
   "merge-properties: trials: with no conflict, swapping the sides gives the same tree"
   "merge-properties: trials: any three texts merge, and markers are written just when conflicts are kept"
   "git-merge: a clean merge is written over our file, with status 0"))
 ("same-edit-p ignores trivia"
  "src/merge.lisp"
  "(equal ta tb)"
  "t"
  ("merge-source: two different new layouts of one node conflict"))
 ("same-edit-p ignores trees"
  "src/merge.lisp"
  "(and ta tb (same-tree-p ta tb))"
  "(and ta tb)"
  ("merge-scripts: two edits of one node conflict, and the base stays there"
   "merge-scripts: two different landings in one gap conflict as :same-gap"))
 ("landing-key ignores mapping"
  "src/merge.lisp"
  "(gethash (second place) mapping (second place))"
  "(second place)"
  ("merge-scripts: a move into an insert both sides made is taken once too"
   "merge-properties: trials: merging two identical changes gives the change, with no conflict"))
 ("ancestors leaves out the root"
  "src/merge.lisp"
  "collect (reverse tail)
        while tail"
  "while tail
        collect (reverse tail)"
  ("merge-scripts: a replace of the whole tree conflicts with any edit under it"))
 ("join joins nothing"
  "src/merge.lisp"
  "(setf (gethash ra parents) rb)"
  "nil"
  ("merge-scripts: an edit under a node the other side deletes conflicts, and so does a move out of it"))
 ("gaps of the base are not shared"
  "src/merge.lisp"
  "(share-gaps :at)
"
  ""
  ("merge-scripts: two sides that land the same things in one gap, in the same order, land them once"
   "merge-scripts: a move into an insert both sides made, by one side only, is taken"
   "merge-properties: trials: merging two identical changes gives the change, with no conflict"))
 ("gaps in inserts are not shared"
  "src/merge.lisp"
  "(share-gaps :in)
"
  ""
  ("merge-scripts: a move into an insert both sides made is taken once too"
   "merge-properties: trials: merging two identical changes gives the change, with no conflict"))
 ("a shared gap ignores order"
  "src/merge.lisp"
  "(every #'same-edit-p as bs)"
  "(every #'same-edit-p as (reverse bs))"
  ("merge-scripts: two sides that land the same things in one gap, in the same order, land them once"
   "merge-properties: trials: merging two identical changes gives the change, with no conflict"))
 ("a shared gap ignores length"
  "src/merge.lisp"
  "(= (length as) (length bs))"
  "t"
  ("merge-scripts: two sides that land in one gap, one landing more, conflict"))
 ("edits that don't land are not shared"
  "src/merge.lisp"
  "(when a (mark a b))"
  "(when nil (mark a b))"
  ("merge-scripts: an edit both sides made the same way is taken once"
   "merge-scripts: a move out of a node both sides delete is taken"
   "merge-scripts: moves out of a node both sides delete, one on each side, are both taken"))
 ("inserts are not mapped"
  "src/merge.lisp"
  "(setf (gethash b mapping) a)"
  "nil"
  ("merge-scripts: a move into an insert both sides made is taken once too"
   "merge-scripts: different moves into an insert both sides made conflict, and the insert is taken"))
 ("mapped-copy maps nothing"
  "src/merge.lisp"
  "(if (and place (eq (first place) :in) (gethash (second place) mapping))"
  "(if nil"
  ("merge-scripts: a move into an insert both sides made, by one side only, is taken"))
 ("shared edits count as the other side"
  "src/merge.lisp"
  "(and (not (eq side :shared)) (not (eq side (gethash edit sides))))"
  "(not (eq side (gethash edit sides)))"
  ("merge-scripts: moves out of a node both sides delete, one on each side, are both taken"))
 ("new layout does not give way"
  "src/merge.lisp"
  "(push (cons edit other) yields)"
  "(push (list edit other :overlap) pairs)"
  ("merge-source: new layout gives way to an edit of the same node, and the edit takes the layout"
   "merge-source: new layout gives way to a delete"
   "merge-source: new layout gives way to a replace that has its own layout"))
 ("an edit conflicts with new layout of its node"
  "src/merge.lisp"
  "(unless (and (eq (edit-kind other) :trivia) (not (eq (edit-kind edit) :trivia)))"
  "(unless nil"
  ("merge-source: lines that both sides' versions of a conflict share are written once, outside the markers"))
 ("a move does not stop the walk"
  "src/merge.lisp"
  "((eq (edit-kind other) :move) (setf move other))"
  "((eq (edit-kind other) :move) nil)"
  ("merge-scripts: an edit under a node the other side moves out of a node it deletes is taken"))
 ("a move out of its own deleted node goes alone"
  "src/merge.lisp"
  "((eq (gethash other sides) (gethash edit sides))
                                   (join parents edit other))"
  "((eq (gethash other sides) (gethash edit sides))
                                   nil)"
  ("merge-scripts: a move out of a node its own side deletes is in the delete's conflict"
   "merge-scripts: the parts of an unwrap go together"))
 ("an edit under its own move never goes with it"
  "src/merge.lisp"
  "(join parents edit move))"
  "nil)"
  ("merge-scripts: an edit under a node its own side moves goes with the move only when the other side deletes above it"
   "merge-properties: trials: any three texts merge, and markers are written just when conflicts are kept"))
 ("an edit under its own move always goes with it"
  "src/merge.lisp"
  "(when (and (eq (gethash move sides) (gethash edit sides))"
  "(when (or (eq (gethash move sides) (gethash edit sides))"
  ("merge-scripts: an edit under a node its own side moves goes with the move only when the other side deletes above it"
   "merge-scripts: an edit under a node the other side moves out of a node it deletes is taken"))
 ("a move into its own insert goes alone"
  "src/merge.lisp"
  "(join parents edit (second place)))"
  "nil)"
  ("merge-scripts: an edit that goes with one in a conflict is in the conflict too"))
 ("new layout goes alone"
  "src/merge.lisp"
  "(equal (edit-place other) (list :at parent index)))
                  (join parents edit other)"
  "(equal (edit-place other) (list :at parent index)))
                  nil"
  ("merge-source: a delete on one side and an edit on the other conflict, with the layout around them"))
 ("new layout ignores a landing before it"
  "src/merge.lisp"
  "(equal (edit-place other) (list :at parent index)))"
  "nil)"
  ("merge-source: new layout that comes with an insert goes with it when the insert is not taken"))
 ("new layout ignores a removal before it"
  "src/merge.lisp"
  "(plusp index)"
  "nil"
  ("merge-source: a delete on one side and an edit on the other conflict, with the layout around them"))
 ("a move and new layout of one node conflict"
  "src/merge.lisp"
  "(not (and (member kind '(:trivia :move))"
  "(not (and nil (member kind '(:trivia :move))"
  ("merge-scripts: new layout and a move of the same node don't conflict"))
 ("landings in one gap don't conflict"
  "src/merge.lisp"
  "(push (list edit other :same-gap) pairs)"
  "nil"
  ("merge-scripts: a conflict both in one gap and of one node is of kind :overlap"))
 ("moves into each other don't conflict"
  "src/merge.lisp"
  "(under-p (edit-path edit) (edit-landing other)))"
  "nil)"
  ("merge-scripts: two moves that each land inside what the other moves conflict"))
 ("landings are not walked"
  "src/merge.lisp"
  "(walk edit landing t)"
  "nil"
  ("merge-scripts: an edit under a node the other side deletes conflicts, and so does a move out of it"
   "merge-properties: trials: any three texts merge, and markers are written just when conflicts are kept"))
 ("sources are not walked"
  "src/merge.lisp"
  "(walk edit source (eq kind :trivia))"
  "nil"
  ("merge-scripts: an edit under a node the other side deletes conflicts, and so does a move out of it"
   "merge-scripts: an edit under a node its own side moves goes with the move only when the other side deletes above it"))
 ("theirs never land first"
  "src/merge.lisp"
  "(if (eq (gethash key first) :theirs)"
  "(if nil"
  ("merge-scripts: take-both lands ours first, or theirs first when asked"
   "merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-both offered for every conflict"
  "src/merge.lisp"
  ":test (lambda (c) (declare (ignore c)) (eq (conflict-kind conflict) :same-gap))"
  ":test (lambda (c) (declare (ignore c)) t)"
  ("merge-scripts: take-both is offered only for a conflict of kind :same-gap"))
 ("take-both takes any side"
  "src/merge.lisp"
  "(unless (member first '(:ours :theirs))"
  "(unless (or t (member first '(:ours :theirs)))"
  ("merge-scripts: take-both refuses a side that is neither :ours nor :theirs"))
 ("merge-conflict not signalled"
  "src/merge.lisp"
  "(restart-case (progn (signal condition) nil)"
  "(restart-case (progn condition nil)"
  ("merge-scripts: an edit under a node its own side moves goes with the move only when the other side deletes above it"
   "merge-source: new layout that comes with an insert goes with it when the insert is not taken"))
 ("take-ours takes theirs"
  "src/merge.lisp"
  "(:ours (setf taken (append taken mine)))"
  "(:ours (setf taken (append taken yours)))"
  ("merge-scripts: take-ours, take-theirs and take-base resolve a conflict"
   "merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-theirs takes ours"
  "src/merge.lisp"
  "(:theirs (setf taken (append taken yours)))"
  "(:theirs (setf taken (append taken mine)))"
  ("merge-scripts: take-ours, take-theirs and take-base resolve a conflict"
   "merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-base takes ours"
  "src/merge.lisp"
  "(:base)"
  "(:base (setf taken (append taken mine)))"
  ("merge-scripts: take-ours, take-theirs and take-base resolve a conflict"
   "merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-both takes only ours"
  "src/merge.lisp"
  "(setf taken (append taken mine yours))"
  "(setf taken (append taken mine))"
  ("merge-scripts: take-both lands ours first, or theirs first when asked"
   "merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("take-both :theirs lands ours first"
  "src/merge.lisp"
  "(setf (gethash (landing-key e mapping) first-side) :theirs)"
  "nil"
  ("merge-scripts: take-both lands ours first, or theirs first when asked"
   "merge-scripts: the functions take-ours, take-theirs, take-base and take-both invoke their restarts"))
 ("a conflict is not kept"
  "src/merge.lisp"
  "(t (push conflict kept))"
  "(t nil)"
  ("merge-scripts: two moves of one node conflict"))
 ("no group is a conflict"
  "src/merge.lisp"
  "(if (and mine yours)"
  "(if nil"
  ("merge-scripts: different moves into an insert both sides made conflict, and the insert is taken"
   "merge-scripts: two edits of one node conflict, and the base stays there"))
 ("the last kind of a group wins"
  "src/merge.lisp"
  "(when (or (eq (third pair) :overlap) (not (gethash root kinds)))"
  "(when t"
  ("merge-scripts: a conflict both in one gap and of one node is of kind :overlap"))
 ("a replace never takes new layout"
  "src/merge.lisp"
  "(not (gethash other substitute))"
  "nil"
  ("merge-source: new layout gives way to an edit of the same node, and the edit takes the layout"))
 ("layout that gives way is kept"
  "src/merge.lisp"
  "(setf ours-only (remove (car yield) ours-only)
                          theirs-only (remove (car yield) theirs-only))"
  "nil"
  ("merge-source: new layout gives way to an edit of the same node, and the edit takes the layout"
   "merge-source: new layout gives way to a delete"))
 ("the whole conflict is an overlap"
  "src/merge.lisp"
  "(make-conflict :whole ours-only theirs-only)"
  "(make-conflict :overlap ours-only theirs-only)"
  ("merge-scripts: edits that don't apply together make one conflict of kind :whole"
   "merge-scripts: a conflict of kind :whole holds every edit not shared"))
 ("take-ours for the whole takes theirs"
  "src/merge.lisp"
  "(:ours ours-only)"
  "(:ours theirs-only)"
  ("merge-scripts: edits that don't apply together make one conflict of kind :whole"))
 ("take-theirs for the whole takes ours"
  "src/merge.lisp"
  "(:theirs theirs-only)"
  "(:theirs ours-only)"
  ("merge-scripts: edits that don't apply together make one conflict of kind :whole"))
 ("the whole conflict is never kept"
  "src/merge.lisp"
  "(if resolution '() (list conflict))"
  "'()"
  ("merge-scripts: edits that don't apply together make one conflict of kind :whole"))
 ("the whole conflict's ours version is theirs"
  "src/merge.lisp"
  "(with ours-only)
"
  "(with theirs-only)
"
  ("merge-properties: trials: any three texts merge, and markers are written just when conflicts are kept"))
 ("the scripts are not checked against the base"
  "src/merge.lisp"
  "(apply-edits base ours)
    (apply-edits base theirs)"
  ""
  ("merge-scripts: a script that doesn't fit the base is an edit-error"))
 ("merge-scripts returns no conflicts"
  "src/merge.lisp"
  "(values script conflicts)))"
  "(values script nil)))"
  ("merge-scripts: different moves into an insert both sides made conflict, and the insert is taken"
   "merge-scripts: two edits of one node conflict, and the base stays there"))
 ("merge-trees passes no keys"
  "src/merge.lisp"
  "(apply #'diff base ours keys) (apply #'diff base theirs keys)"
  "(diff base ours) (diff base theirs)"
  ("merge-trees: merge-trees passes its keys on to diff"))
 ("text-lines drops a last line with no line feed"
  "src/merge.lisp"
  "(when (< start (length text))
      (push (subseq text start) lines))"
  ""
  ("merge-source: two replaces merge by lines when the old form is opaque, or either new one is"
   "merge-source: two replaces over the node budget merge by lines, when either was"
   "merge-lines: the lines of a text keep their line feeds, and the last line may have none"))
 ("without resolving, a chunk is stable"
  "src/merge.lisp"
  "((not resolve) (list :changed b o r))"
  "((not resolve) (list :stable o))"
  ("merge-lines: without resolving, every change is a changed chunk"))
 ("two sides the same are a conflict"
  "src/merge.lisp"
  "((equal o r) (list :stable o))"
  "((equal o r) (list :changed b o r))"
  ("merge-lines: the same change on both sides is taken once"))
 ("a change of theirs alone takes ours"
  "src/merge.lisp"
  "((equal b o) (list :stable r))"
  "((equal b o) (list :stable o))"
  ("merge-lines: changes on both sides to different lines are both taken"
   "merge-lines: lines added at the start and at the end"
   "git-merge: a side that is not UTF-8 is merged by lines, octet for octet, with a fallback for the reason :not-utf-8"
   "git-merge: a structural merge that fails falls back to a merge of lines, with a fallback for the reason :error"))
 ("a change of ours alone takes theirs"
  "src/merge.lisp"
  "((equal b r) (list :stable o))"
  "((equal b r) (list :stable r))"
  ("merge-lines: a change on one side is taken"))
 ("the diff3 style shows no base"
  "src/merge.lisp"
  "(when (eq style :diff3)"
  "(when nil"
  ("merge-source: the :diff3 style shows the base's lines too"
   "merge-source: the labels and the length of the markers can be set, and an empty label leaves a bare marker"))
 ("an empty label is written"
  "src/merge.lisp"
  "(when (and label (plusp (length label)))"
  "(when label"
  ("merge-source: the labels and the length of the markers can be set, and an empty label leaves a bare marker"))
 ("no line feed is added before a marker"
  "src/merge.lisp"
  "(when (and last (or (zerop (length last))"
  "(when (and nil last (or (zerop (length last))"
  ("merge-lines: a side whose last line has no line feed gets one before the next marker"))
 ("changed chunks are not counted"
  "src/merge.lisp"
  "(incf count)
              (marker #\\< ours-label)"
  "(marker #\\< ours-label)"
  ("git-merge: a merge of lines in a fallback writes the labels in its markers"))
 ("the middle marker is dashes"
  "src/merge.lisp"
  "(marker #\\= nil)"
  "(marker #\\- nil)"
  ("merge-source: a form moved and changed on one side, and changed on the other, conflicts where it moved"
   "merge-source: the same form landed with different layout on each side conflicts"))
 ("a line merge with a conflict is taken"
  "src/merge.lisp"
  "(unless (find :changed chunks :key #'first)"
  "(progn"
  ("merge-source: two changes to one line of opaque text conflict"))
 ("an opaque base node does not fall back"
  "src/merge.lisp"
  "(or (eq (node-kind old) :opaque)"
  "(or nil"
  ("merge-source: two replaces merge by lines when the old form is opaque, or either new one is"))
 ("our opaque node does not fall back"
  "src/merge.lisp"
  "(eq (node-kind (edit-tree a)) :opaque)"
  "nil"
  ("merge-source: two replaces merge by lines when the old form is opaque, or either new one is"))
 ("their opaque node does not fall back"
  "src/merge.lisp"
  "(eq (node-kind (edit-tree b)) :opaque)"
  "nil"
  ("merge-source: two replaces merge by lines when the old form is opaque, or either new one is"))
 ("our replace over the budget does not fall back"
  "src/merge.lisp"
  "(eq (provenance-fallback (edit-provenance a)) :over-budget)"
  "nil"
  ("merge-source: two replaces over the node budget merge by lines, when either was"))
 ("their replace over the budget does not fall back"
  "src/merge.lisp"
  "(eq (provenance-fallback (edit-provenance b)) :over-budget)"
  "nil"
  ("merge-source: two replaces over the node budget merge by lines, when either was"))
 ("the merge of lines signals nothing"
  "src/merge.lisp"
  "(signal 'diff-fallback :reason reason :from :common-lisp :to :lines)"
  "nil"
  ("merge-source: two changes to opaque text merge by lines when they touch lines apart"))
 ("any two edits fall back"
  "src/merge.lisp"
  "(when (and (eq (edit-kind a) :replace) (eq (edit-kind b) :replace)"
  "(when (and t"
  ("merge-source: a comment one side adds or changes above a form the other side deletes conflicts"
   "merge-properties: trials: any three texts merge, and markers are written just when conflicts are kept"))
 ("the merge of lines is not used"
  "src/merge.lisp"
  "(invoke-restart (find-restart 'use-edits condition) edits)"
  "nil"
  ("merge-source: two changes to opaque text merge by lines when they touch lines apart"))
 ("the edits of the merge of lines are dropped"
  "src/merge.lisp"
  "(setf taken (append taken (second resolution))
                             ours (append ours (second resolution)))"
  "nil"
  ("merge-source: two changes to opaque text merge by lines when they touch lines apart"))
 ("lines both sides make the same are marked"
  "src/merge.lisp"
  "(equal (third chunk) (fourth chunk)))"
  "nil)"
  ("merge-source: lines that both sides' versions of a conflict share are written once, outside the markers"))
 ("merge-source takes any style"
  "src/merge.lisp"
  "(unless (member style '(:merge :diff3))"
  "(unless (or t (member style '(:merge :diff3)))"
  ("merge-source: merge-source refuses a style, a marker size or a label it can't use"))
 ("merge-source takes a marker size of 0"
  "src/merge.lisp"
  "(unless (typep marker-size '(integer 1))"
  "(unless (typep marker-size 'integer)"
  ("merge-source: merge-source refuses a style, a marker size or a label it can't use"))
 ("merge-source takes any label"
  "src/merge.lisp"
  "(unless (stringp label)"
  "(unless (or t (stringp label))"
  ("merge-source: merge-source refuses a style, a marker size or a label it can't use"))
 ("a clean source merge counts one"
  "src/merge.lisp"
  "(values merged '() 0)"
  "(values merged '() 1)"
  ("merge-source: edits to different forms merge, and the rest is kept as it was"
   "git-merge: text that isn't ASCII is written back in UTF-8"))
 ("merge-source swaps the labels"
  "src/merge.lisp"
  ":ours-label ours-label"
  ":ours-label theirs-label"
  ("merge-source: a form moved and changed on one side, and changed on the other, conflicts where it moved"
   "merge-source: the same form landed with different layout on each side conflicts"))
 ("merge-source ignores the style"
  "src/merge.lisp"
  "(write-merged chunks out :style style"
  "(write-merged chunks out :style :merge"
  ("merge-source: the :diff3 style shows the base's lines too"
   "merge-source: the labels and the length of the markers can be set, and an empty label leaves a bare marker"))
 ("--diff3 is ignored"
  "src/git.lisp"
  "(setf style :diff3)"
  "(setf style :merge)"
  ("git-merge: --diff3 and the marker size"))
 ("--help for --merge prints nothing"
  "src/git.lisp"
  "(write-string *merge-usage* stream)"
  "nil"
  ("git-merge: --help prints the usage, with status 0"))
 ("an unknown option for --merge is a file"
  "src/git.lisp"
  "(usage-problem \"There is no option ~A for --merge.\" word)"
  "(return)"
  ("git-merge: a mistake in the words, or a marker size that isn't one, gives status 2 and the usage"))
 ("nine words are taken"
  "src/git.lisp"
  "(unless (<= 3 (length words) 8)"
  "(unless (<= 3 (length words) 9)"
  ("git-merge: a mistake in the words, or a marker size that isn't one, gives status 2 and the usage"))
 ("%S %X %Y are labels"
  "src/git.lisp"
  "(if (member label '(\"%S\" \"%X\" \"%Y\") :test #'string=)"
  "(if nil"
  ("git-merge: the labels default, and %S, %X and %Y as git before 2.44 leaves them count as not given"))
 ("the marker size is 8 unless given"
  "src/git.lisp"
  "(count-option \"The marker size\" size-word) 7)"
  "(count-option \"The marker size\" size-word) 8)"
  ("git-merge: the labels default, and %S, %X and %Y as git before 2.44 leaves them count as not given"))
 ("a marker size of 0 is taken"
  "src/git.lisp"
  "(when (zerop size)"
  "(when nil"
  ("git-merge: a mistake in the words, or a marker size that isn't one, gives status 2 and the usage"))
 ("a binary side gives status 0"
  "src/git.lisp"
  "                  1)
                (let ((texts"
  "                  0)
                (let ((texts"
  ("git-merge: a binary side keeps our file as it is, with status 1 and a fallback for the reason :binary"))
 ("a binary side signals nothing"
  "src/git.lisp"
  "(signal 'diff-fallback :reason :binary :from :common-lisp :to :binary)
                  (format error-stream"
  "(format error-stream"
  ("git-merge: a binary side keeps our file as it is, with status 1 and a fallback for the reason :binary"))
 ("a side not UTF-8 signals nothing"
  "src/git.lisp"
  "(signal 'diff-fallback :reason :not-utf-8 :from :common-lisp :to :lines)
                            (multiple-value-bind"
  "(multiple-value-bind"
  ("git-merge: a side that is not UTF-8 is merged by lines, octet for octet, with a fallback for the reason :not-utf-8"))
 ("a failed structural merge signals nothing"
  "src/git.lisp"
  "(signal 'diff-fallback :reason :error :from :common-lisp :to :lines)
                                  (apply"
  "(apply"
  ("git-merge: a structural merge that fails falls back to a merge of lines, with a fallback for the reason :error"))
 ("a failed structural merge gives nothing"
  "src/git.lisp"
  "(apply #'merge-text-lines (append texts (list style size label-list))))"
  "(values \"\" 0))"
  ("git-merge: a structural merge that fails falls back to a merge of lines, with a fallback for the reason :error"))
 ("a side not UTF-8 is written as UTF-8"
  "src/git.lisp"
  "(values (map '(vector (unsigned-byte 8)) #'char-code text) count)"
  "(values (encode-utf-8 text) count)"
  ("git-merge: a side that is not UTF-8 is merged by lines, octet for octet, with a fallback for the reason :not-utf-8"
   "git-merge: a merge of lines in a fallback writes the labels in its markers"))
 ("a conflict gives status 0"
  "src/git.lisp"
  "(if (zerop count) 0 1)"
  "(if (zerop count) 0 0)"
  ("git-merge: a conflict is written with git's markers and the labels, with status 1"
   "git-merge: a merge of lines in a fallback writes the labels in its markers"))
 ("the merge is not written"
  "src/git.lisp"
  "(write-sequence octets out))"
  "nil)"
  ("git-merge: a clean merge is written over our file, with status 0"
   "git-merge: a conflict is written with git's markers and the labels, with status 1"))
 ("a mistake for --merge shows no usage"
  "src/git.lisp"
  "(format error-stream \"~%~A\" *merge-usage*))"
  "nil)"
  ("git-merge: a mistake in the words, or a marker size that isn't one, gives status 2 and the usage"))
 ("a mistake for --merge gives status 1"
  "src/git.lisp"
  "(format error-stream \"~%~A\" *merge-usage*))
      2)))"
  "(format error-stream \"~%~A\" *merge-usage*))
      1)))"
  ("git-merge: a file that can't be read, or written, gives status 2"
   "git-merge: a word of one or two characters is a file and not an option"))
 ("the structural merge swaps labels"
  "src/git.lisp"
  ":ours-label (second labels)
                                     :theirs-label (third labels))"
  ":ours-label (third labels)
                                     :theirs-label (second labels))"
  ("git-merge: a conflict is written with git's markers and the labels, with status 1"
   "git-merge: the labels default, and %S, %X and %Y as git before 2.44 leaves them count as not given"))
 ("the merge of lines swaps labels"
  "src/git.lisp"
  ":ours-label (second labels)
                                            :theirs-label (third labels))"
  ":ours-label (third labels)
                                            :theirs-label (second labels))"
  ("git-merge: a merge of lines in a fallback writes the labels in its markers"))
 ("encode-utf-8 writes 2 octets wrong"
  "src/source.lisp"
  "(put (logior #xC0 (ash code -6)))"
  "(put (logior #xC0 (ash code -5)))"
  ("git-merge: text that isn't ASCII is written back in UTF-8"))
 ("encode-utf-8 writes 3 octets wrong"
  "src/source.lisp"
  "(put (logior #xE0 (ash code -12)))"
  "(put (logior #xF0 (ash code -12)))"
  ("git-merge: text that isn't ASCII is written back in UTF-8"))
 ("encode-utf-8 writes 4 octets wrong"
  "src/source.lisp"
  "(put (logior #xF0 (ash code -18)))"
  "(put (logior #xE0 (ash code -18)))"
  ("git-merge: text that isn't ASCII is written back in UTF-8"))
 ("encode-utf-8 writes ASCII wrong"
  "src/source.lisp"
  "(cond ((< code #x80) (put code))"
  "(cond ((< code #x40) (put code))"
  ("git-merge: a clean merge is written over our file, with status 0"))
 ("merge-conflict is an error"
  "src/conditions.lisp"
  "(define-condition merge-conflict (structural-diff-condition)"
  "(define-condition merge-conflict (structural-diff-error)"
  ("merge-scripts: different moves into an insert both sides made conflict, and the insert is taken"
   "merge-trees: a conflict keeps the base there and is returned"))
 ("merge-conflict has no report"
  "src/conditions.lisp"
  "The two sides of a merge conflict."
  ""
  ("merge-scripts: merge-conflict is a condition of the library, not an error, with a report"))
 ("take-both is not exported"
  "src/package.lisp"
  "#:take-both"
  ""
  ("merge-scripts: take-both lands ours first, or theirs first when asked"
   "exports: every exported symbol has a test that mentions it"))
 ("a file not written gives another message"
  "src/git.lisp"
  "(format nil \"Can't write ~A: ~A\" file"
  "(format nil \"Can't save ~A: ~A\" file"
  ("git-merge: a file that can't be read, or written, gives status 2"))
 ("a group that is not a conflict takes all but its first edit"
  "src/merge.lisp"
  "(setf taken (append taken edits))"
  "(setf taken (append taken (rest edits)))"
  ("merge-scripts: edits of different nodes are all taken, with no conflict"
   "merge-scripts: an edit under a node the other side moves is taken, and goes with the move"
   "merge-scripts: merge-scripts takes lists of edits as well as scripts"
   "merge-trees: edits to different parts of two trees merge"
   "merge-trees: two changes inside one list merge when they touch different elements"
   "merge-source: an unwrap on one side and an edit inside on the other merge"
   "merge-source: a move on one side and an edit of the moved form on the other merge"
   "merge-source: a delete of a form on one side and an edit of the next on the other merge"
   "merge-source: an unchanged side gives the other side's text exactly"
   "merge-properties: trials: merging a change against an unchanged side gives the change"))
 ("an edit under a node the other side moves conflicts with the move"
  "src/merge.lisp"
  "((eq (edit-kind other) :move) (setf move other))"
  "((eq (edit-kind other) :move) (setf move other) (when (other-side-p other edit) (clash edit other)))"
  ("merge-scripts: an edit under a node the other side moves is taken, and goes with the move"
   "merge-scripts: an edit under a node its own side moves goes with the move only when the other side deletes above it"))
 ("take-ours fails where its restart is not active"
  "src/merge.lisp"
  "(let ((restart (find-restart 'take-ours condition)))
    (when restart (invoke-restart restart))))"
  "(let ((restart (find-restart 'take-ours condition)))
    (invoke-restart restart)))"
  ("merge-scripts: the functions return NIL where their restart is not active"))
 ("merge-scripts refuses lists of edits"
  "src/merge.lisp"
  "(let ((ours (edit-list ours))"
  "(let ((ours (if (listp ours) (error \"No lists.\") (edit-list ours)))"
  ("merge-scripts: merge-scripts takes lists of edits as well as scripts"
   "merge-properties: trials: edits that share no node merge without conflict, as if made together"))
 ("merge-scripts hides errors"
  "src/merge.lisp"
  "(multiple-value-bind (script conflicts) (merge-edits base ours theirs)"
  "(multiple-value-bind (script conflicts) (ignore-errors (merge-edits base ours theirs))"
  ("merge-scripts: take-both refuses a side that is neither :ours nor :theirs"))
 ("merge-trees gives the base"
  "src/merge.lisp"
  "(values (apply-edits base script) conflicts)"
  "(values base conflicts)"
  ("merge-trees: edits to different parts of two trees merge"
   "merge-trees: two changes inside one list merge when they touch different elements"))
 ("merge-trees hides errors"
  "src/merge.lisp"
  "(merge-scripts base (apply #'diff base ours keys) (apply #'diff base theirs keys))"
  "(ignore-errors (merge-scripts base (apply #'diff base ours keys) (apply #'diff base theirs keys)))"
  ("merge-trees: merge-trees refuses sides that are not nodes"))
 ("a clean source merge gives ours"
  "src/merge.lisp"
  "(if (null conflicts)
            (values merged '() 0)"
  "(if (null conflicts)
            (values (patch-source tree (diff-source tree ours)) '() 0)"
  ("merge-source: edits to different forms merge, and the rest is kept as it was"
   "merge-source: an unwrap on one side and an edit inside on the other merge"
   "merge-properties: trials: a source merge against an unchanged side, or of two identical sides, gives that side's text"))
 ("an edit both sides made is taken twice"
  "src/merge.lisp"
  "(when (eq (gethash edit wanted) t)"
  "(when (gethash edit wanted)"
  ("merge-scripts: an edit both sides made the same way is taken once"))
 ("every two replaces fall back"
  "src/merge.lisp"
  "(eq (provenance-fallback (edit-provenance b)) :over-budget))
                                :over-budget))))"
  "(eq (provenance-fallback (edit-provenance b)) :over-budget))
                                :over-budget)
                               (t :over-budget))))"
  ("merge-source: two replaces of a node neither opaque nor over the budget don't fall back"))
 ("different changes to one line take ours"
  "src/merge.lisp"
  "(t (list :changed b o r))"
  "(t (list :stable o))"
  ("merge-lines: different changes to one line are a conflict"))
 ("independent-halves keeps nothing"
  "tests/merge.lisp"
  "(when (notany (lambda (other) (touch-p edit other)) (nth (- 1 side) halves))"
  "(when nil"
  ("merge-helpers: independent-halves keeps, on one side or the other, every edit that touches no other"))
 ("edit-list names a list of the script it refuses"
  "src/edits.lisp"
  "(error 'structural-diff-type-error :datum script
                                         :expected-type '(or edit-script list))"
  "(error 'structural-diff-type-error :datum (list script)
                                         :expected-type '(or edit-script list))"
  ("merge-scripts: merge-scripts refuses a base that is not a node, and scripts that are not scripts"))
 ("a new comment above a deleted form is dropped as before"
  "src/merge.lisp"
  "(push (list trivia other :overlap) pairs)
                               (push trivia conflicting)"
  "nil"
  ("merge-source: a comment one side adds or changes above a form the other side deletes conflicts"
   "merge-source: a comment added inside a form the other side deletes conflicts too"))
 ("a comment in conflict is still taken out of the sides"
  "src/merge.lisp"
  "(push trivia conflicting)"
  "nil"
  ("merge-source: a comment one side adds or changes above a form the other side deletes conflicts"
   "merge-source: a comment added inside a form the other side deletes conflicts too"))
 ("a comment taken out conflicts too"
  "src/merge.lisp"
  "(when (set-difference (trivia-comments (edit-tree trivia))"
  "(when (set-exclusive-or (trivia-comments (edit-tree trivia))"
  ("merge-source: a comment taken out above a form the other side deletes gives way"))
 ("a new comment conflicts where a replace keeps the layout"
  "src/merge.lisp"
  "(cond ((not keeps)"
  "(cond ((or t (not keeps))"
  ("merge-source: a comment added above a form the other side edits, or replaces keeping the layout, is kept"))
 ("white space counts as a comment"
  "src/merge.lisp"
  "(member (first piece) '(:comment :block-comment))"
  "(member (first piece) '(:comment :block-comment :whitespace))"
  ("merge-source: new layout gives way to a delete"))
 ("a block comment is not a comment"
  "src/merge.lisp"
  "(member (first piece) '(:comment :block-comment))"
  "(member (first piece) '(:comment))"
  ("merge-source: a comment one side adds or changes above a form the other side deletes conflicts"))

 ;;; The output targets: the description, the marker tree, the text view,
 ;;; the ranges, HTML and their check, with the file-opening comments.
 ("a blank line needs only one line end"
  "src/source.lisp"
  "(>= (line-end-count (second piece)) 2)"
  "(>= (line-end-count (second piece)) 1)"
  ("source: the comments that open a file, with a blank line after them, are the root's"
   "source: trivia before a node is its :before, split into pieces"))
 ("no opening comments are ever the root's"
  "src/source.lisp"
  "(setf count index)"
  "(setf count 0)"
  ("source: the comments that open a file, with a blank line after them, are the root's"
   "level-text: the comments that open a file stay where they are when the first form moves"))
 ("a lone CR is not a line end"
  "src/source.lisp"
  "count (or (char= char #\\Linefeed)
                  (and (char= char #\\Return)"
  "count (or (char= char #\\Linefeed)
                  (and nil (char= char #\\Return)"
  ("source: a blank line counts once for CR LF, and a lone CR counts"))
 ("CR LF counts twice"
  "src/source.lisp"
  "(not (and (< (1+ index) (length string))"
  "(not (and nil (< (1+ index) (length string))"
  ("source-properties: trials: generated text reads back as it was described"
   "source: a blank line counts once for CR LF, and a lone CR counts"))
 ("a script with no edits names no definition"
  "src/description.lisp"
  "(t (make-provenance :definition (and source-p :common-lisp)))"
  "(t (make-provenance :definition nil))"
  ("description: a script with no edits names the definition the base's kind suggests, at level 1"))
 ("a change of trivia in a tree is always layout"
  "src/description.lisp"
  "        :layout
        :comment)))"
  "        :layout
        :layout)))"
  ("level-details: a change of trivia in a tree that is not source is a comment or layout"))
 ("a tree's changes come in reverse"
  "src/description.lisp"
  "(values (nreverse changes) table)"
  "(values changes table)"
  ("description: a description of a tree that is not source lists its changes in the order of the script"))
 ("a tree's moves get no group"
  "src/description.lisp"
  "(and (member kind '(:move :wrap :unwrap)) (group kind))"
  "nil"
  ("description: a wrap and an unwrap are one change each, with their moves in it"))
 ("touching spans are not merged"
  "src/description.lisp"
  "(if (and merged (= (cdr (first merged)) (car span)))"
  "(if nil"
  ("description: a description of source holds the definition, the level and the changes in reading order"
   "level-text: each range gives its group, its level and its record, and a second value names the definition and the level"))
 ("a wrap holds nothing of the other side"
  "src/description.lisp"
  "(when (< (first positions) index (car (last positions)))"
  "(when nil"
  ("description: a wrap in the text holds, in the base, what it takes in, and an unwrap, in the target, what it lets go"
   "level-text: the ranges of a wrap and an unwrap give what they hold on the other side"))
 ("every move of source is number 0"
  "src/description.lisp"
  "(:move (list :move (gethash key numbers)))"
  "(:move (list :move 0))"
  ("source-rendering: layout inside a mark of its own side is plain text of that mark"
   "source-rendering: the inline view marks deletions, insertions and the two ends of a move"))
 ("the record of a change of source is a new one"
  "src/description.lisp"
  "(record (if edit (edit-provenance edit) provenance))"
  "(record (if edit (make-provenance) provenance))"
  ("description: the record of a change is the provenance of its edit"))
 ("a part has no change"
  "src/description.lisp"
  "(gethash (segment-change segment) table)
                                         base-start"
  "nil
                                         base-start"
  ("description: a part has its text, its marks with their changes, its change and where it starts"))
 ("a part's starts are swapped"
  "src/description.lisp"
  "base-start target-start))
                tree edits table"
  "target-start base-start))
                tree edits table"
  ("description: the parts of a description give the base on one side and the target on the other"))
 ("describe-diff takes anything"
  "src/description.lisp"
  "(unless (or (stringp base) (typep base 'node))"
  "(unless (or t (stringp base) (typep base 'node))"
  ("description: describe-diff checks its arguments"))
 ("changes are numbered from 0"
  "src/description.lisp"
  "for number from 1"
  "for number from 0"
  ("description: a part has its text, its marks with their changes, its change and where it starts"
   "description: a description of source holds the definition, the level and the changes in reading order"))
 ("a description is a vector"
  "src/description.lisp"
  "(defstruct (diff-description (:conc-name description-)"
  "(defstruct (diff-description (:type vector) (:conc-name description-)"
  ("description: a description, its changes and its parts are of types of their own"))
 ("a definition's name is its symbol's"
  "src/description.lisp"
  "(string-capitalize (substitute #\\Space #\\- (symbol-name definition)))"
  "(symbol-name definition)"
  ("git-command: git difftool's two words: the file names and the source diff"
   "source-rendering: to a stream, it writes the view and returns nil"))
 ("a definition given as a string is upcased"
  "src/description.lisp"
  "((stringp definition) definition)"
  "((stringp definition) (string-upcase definition))"
  ("level-details: a definition and a level are named as given: a keyword, a string, a symbol or none"))
 ("level 1 is not named layout"
  "src/description.lisp"
  "\"level 1 (layout)\""
  "\"level 1\""
  ("git-command: git difftool's two words: the file names and the source diff"
   "source-rendering: to a stream, it writes the view and returns nil"))
 ("counts are always plural"
  "src/description.lisp"
  "(if (= count 1) singular plural)"
  "plural"
  ("git-command: git difftool's two words: the file names and the source diff"
   "source-rendering: to a stream, it writes the view and returns nil"))
 ("the summary always counts layout"
  "src/description.lisp"
  "(or layout (not (eq kind :layout)))"
  "t"
  ("html: the HTML of the fixture is the same on every implementation"
   "level-text: the text view starts with a line that names the definition and the level and counts the changes"))
 ("no changes is said otherwise"
  "src/description.lisp"
  "((null words) \"no changes\")"
  "((null words) \"nothing\")"
  ("level-text: the text view starts with a line that names the definition and the level and counts the changes"))
 ("a vector of source is a list in the marker tree"
  "src/rendering.lisp"
  "(:vector (make-source-form label parts \")\"))"
  "(:vector parts)"
  ("level-markers: a source token and a source form keep their text"))
 ("tokens are upcased"
  "src/rendering.lisp"
  "(make-source-token label))"
  "(make-source-token (string-upcase label)))"
  ("level-markers: a marker tree of source prints its tokens and forms as written, and interns no symbol"
   "level-markers: the marker tree names the definition and the level at its head"))
 ("a token prints quoted"
  "src/rendering.lisp"
  "(write-string (source-token-text token) stream)"
  "(prin1 (source-token-text token) stream)"
  ("level-markers: the marker tree names the definition and the level at its head"))
 ("a source token has no keyword constructor"
  "src/rendering.lisp"
  "(:constructor make-source-token-from-keys)"
  ""
  ("level-markers: printed readably, a source token and a source form read back"))
 ("a dotted list loses its dot"
  "src/rendering.lisp"
  "(list (make-source-token \".\"))"
  "'()"
  ("level-markers: a marker tree of source prints its tokens and forms as written, and interns no symbol"))
 ("trivia markers show without being asked for"
  "src/rendering.lisp"
  "(if (and trivia edit)"
  "(if edit"
  ("level-markers: comments and layout show in the marker tree only when asked for"
   "output-target-checks: a change of layout alone shows on no target unless it is asked for, and as layout when it is"))
 ("every comment marker goes before the node"
  "src/rendering.lisp"
  "(if (eq part :before)"
  "(if t"
  ("level-markers: a comment at the end of a list, and the comments that open a file, show as such"))
 ("layout at the end is no marker"
  "src/rendering.lisp"
  "(t (push (make-marker :layout nil '()) end))"
  "(t nil)"
  ("level-markers: a change of layout at the end of a list is a marker of its own"
   "output-target-checks: trials: every output target shows every diff of random texts as its description says"))
 ("the opening comments are dropped from the marker tree"
  "src/rendering.lisp"
  "(append (butlast objects) (car (last objects)))"
  "(car (last objects))"
  ("level-markers: a comment at the end of a list, and the comments that open a file, show as such"))
 ("a moved node lands without its comments"
  "src/rendering.lisp"
  "(let ((objects (with-trivia occ (from-base occ))))"
  "(let ((objects (list (from-base occ))))"
  ("level-markers: a moved node's comments show with it where it lands"))
 ("the marker tree's head has no level"
  "src/rendering.lisp"
  ":level (description-level description)"
  ":level nil"
  ("level-markers: the marker tree names the definition and the level at its head"
   "rendering: no edits give the base back as an object, and a list of edits will do"))
 ("an insert of a wrap is always a wrap marker"
  "src/rendering.lisp"
  "(mark edit (if (eq (kind edit) :wrap) :wrap :insert)"
  "(mark edit :wrap"
  ("rendering: a move into an insert is marked inside the insert"
   "rendering: an insert, a delete and a replace are marked where they happen"))
 ("ranges have no group"
  "src/text.lisp"
  ":group (change-group change) :level (change-level change)"
  ":group nil :level (change-level change)"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-changes: each change is a kind, the ranges of both sides and a move number"))
 ("ranges' second value names no definition"
  "src/text.lisp"
  "(list :definition (description-definition description)"
  "(list :definition nil"
  ("output-target-checks: every output target of the fixture shows what its description says"
   "level-text: each range gives its group, its level and its record, and a second value names the definition and the level"))
 ("ranges list layout without being asked"
  "src/text.lisp"
  "(:layout (when layout (add"
  "(:layout (when t (add"
  ("source-changes: a delete is listed for each stretch it takes, without what moves out of it"
   "source-changes: each change is a kind, the ranges of both sides and a move number"))
 ("a wrap is marked as an insert"
  "src/text.lisp"
  "(:wrap (format nil \"{&~@[~A ~]\" label))"
  "(:wrap (format nil \"{+~@[~A ~]\" label))"
  ("level-details: a wrap or an unwrap inside a moved form shows as such where the form lands and where it leaves"))
 ("a wrap is coloured as a move"
  "src/text.lisp"
  "((:wrap :unwrap) 35)"
  "((:wrap :unwrap) 36)"
  ("level-text: a wrap and an unwrap show as such, inline and side by side, plain and in colour"))
 ("the text view has no head"
  "src/text.lisp"
  "(write-line (summary description layout) stream)"
  ""
  ("source-rendering: a mark hugs what it marks, and the white space before a deleted form still shows"
   "source-rendering: the inline view marks deletions, insertions and the two ends of a move"))
 ("source-changes takes any base"
  "src/text.lisp"
  "(unless (source-p base)"
  "(unless (or t (source-p base))"
  ("html: render-html checks its arguments"))
 ("a wrap shows across a kept node"
  "src/source-diff.lisp"
  "(gone-between-p removed parent gap first last)"
  "t"
  ("level-details: a wrap shows as such only when its nodes sit together where it lands, with nothing kept between"))
 ("an unwrap shows across a kept node"
  "src/source-diff.lisp"
  "(gone-between-p removed parent gap index index)"
  "t"
  ("html-properties: trials: the HTML is well formed and gives back both texts"
   "level-details: an unwrap shows as such only when its children land together beside it, with nothing kept between"))
 ("a wrap shows with other landings in its gaps"
  "src/source-diff.lisp"
  "(gaps-clear-p landings parent (min gap first) (max gap (1+ last)) (list edit))"
  "t"
  ("description: a wrap whose nodes can't be shown where they are is an insert and moves"
   "level-markers: a wrap that can't be shown where its nodes are shows as an insert and moves"))
 ("an unwrap shows with other landings beside it"
  "src/source-diff.lisp"
  "(gaps-clear-p landings parent (min gap index) (max gap (1+ index)) moves)"
  "t"
  ("description: an unwrap whose children land with something else is a delete and moves"
   "description: trials: the parts of every description give both texts"))
 ("no wrap is shown as such"
  "src/source-diff.lisp"
  "(:insert (and (eq (edit-shape edit) :wrap)"
  "(:insert (and nil (eq (edit-shape edit) :wrap)"
  ("description: a wrap and an unwrap are one change each, with their moves in it"
   "rendering: a wrap shows what it takes in, and an unwrap what it lets go, with no moves"))
 ("the white space that ends a wrap is inside its mark"
  "src/source-diff.lisp"
  "(put-space (subseq pieces 0 (leading-count pieces)) styles :layout-new)
                         (put (pieces-text (nthcdr (leading-count pieces) pieces)) wrap insert)"
  "(put (pieces-text pieces) wrap insert)"
  ("level-text: the white space that ends a wrap or an unwrap is outside its mark"))
 ("an apostrophe is not escaped"
  "src/html.lisp"
  "(#\\' (write-string \"&#39;\" stream))"
  "(#\\' (write-char #\\' stream))"
  ("html: compared text is escaped, control characters and carriage returns too"))
 ("a carriage return is not escaped"
  "src/html.lisp"
  "(and (< code 32) (/= code 9) (/= code 10))"
  "(and (< code 32) (/= code 9) (/= code 10) (/= code 13))"
  ("html: compared text is escaped, control characters and carriage returns too"))
 ("compared text is not escaped"
  "src/html.lisp"
  "        (write-escaped text stream)))"
  "        (write-string text stream)))"
  ("html-properties: trials: the HTML is well formed and gives back both texts"
   "html: compared text is escaped, control characters and carriage returns too"))
 ("both ends of a move have one id"
  "src/html.lisp"
  "(case kind (:move-from \"from\") (:move-to \"to\"))"
  "nil"
  ("html: the two ends of a move link to each other, and each change's first element has an id"
   "html: the HTML of the fixture is the same on every implementation"))
 ("every element has an id"
  "src/html.lisp"
  "(first (not (gethash key *opened*)))"
  "(first t)"
  ("html: a fragment is the div alone, with its head"))
 ("a fallback is not named"
  "src/html.lisp"
  "(when (provenance-fallback record)"
  "(when nil"
  ("html: a fallback is named on the elements of its change"))
 ("layout is not shown with layout"
  "src/html.lisp"
  "(layout (push mark shown))"
  "(layout nil)"
  ("html: with layout, a change of white space is an element of its own kind, and without, it is not there"))
 ("the space before a deleted form keeps its own kind"
  "src/html.lisp"
  "(if (eq (car mark) :space-old) (cons :layout-old (cdr mark)) mark)"
  "mark"
  ("level-details: side by side, with layout, the white space before a deleted form is layout of the base"))
 ("a cell keeps its line end"
  "src/html.lisp"
  "(string-right-trim '(#\\Linefeed #\\Return) text)"
  "text"
  ("html: side by side, a table has a row for each line of each side, without its line end"))
 ("the stylesheet is left out of a page"
  "src/html.lisp"
  "\"<style>~%~A</style>~%\""
  "\"<style>~%~*</style>~%\""
  ("html: a page has a doctype, a title, the stylesheet and the diff"))
 ("a linked stylesheet has no rel"
  "src/html.lisp"
  "(write-string \"<link rel=\\\"stylesheet\\\" href=\\\"\" stream)"
  "(write-string \"<link href=\\\"\" stream)"
  ("html: a page links a stylesheet given by name, or has none"))
 ("the div names no style"
  "src/html.lisp"
  "(write-diff-head stream (format nil \"csd-diff csd-~A\" (attribute-text style))"
  "(write-diff-head stream (format nil \"csd-diff\")"
  ("html: a fragment is the div alone, with its head"
   "html: a page has a doctype, a title, the stylesheet and the diff"))
 ("render-html to a stream returns t"
  "src/html.lisp"
  "(progn (render stream) nil)"
  "(progn (render stream) t)"
  ("html: to a stream, it writes the HTML and returns nil"))
 ("render-html takes any id prefix"
  "src/html.lisp"
  "(list id-prefix 'string)"
  "(list id-prefix t)"
  ("html: render-html checks its arguments"))
 ("write-stylesheet drops a character"
  "src/html.lisp"
  "(write-string *stylesheet* out))"
  "(write-string (subseq *stylesheet* 1) out))"
  ("html: the stylesheet is ASCII, and write-stylesheet writes it to a file"))
 ("the stylesheet is not ASCII"
  "src/html.lisp"
  ".csd-layout { background: #fff8c5; }"
  ".csd-layout { background: #fff8c5; } /* … */"
  ("html: the stylesheet is ASCII, and write-stylesheet writes it to a file"
   "html: the HTML of the fixture is the same on every implementation"))
 ("HTML always names a definition"
  "src/html.lisp"
  "(when (description-definition description)"
  "(when t"
  ("level-details: with no definition, HTML names none, and the targets still agree"))
 ("check-output-targets finds every text head wrong"
  "src/checks.lisp"
  "(unless (string= head summary)"
  "(unless (string/= head summary)"
  ("output-target-checks: a change of layout alone shows on no target unless it is asked for, and as layout when it is"
   "output-target-checks: every output target of the fixture shows what its description says"))
 ("check-output-targets never reports an extra element"
  "src/checks.lisp"
  "(problem :html :extra)"
  "nil"
  ("output-target-failures: check-output-targets reports an element of HTML that is no change of the description"))
 ("check-output-targets never reports layout in HTML"
  "src/checks.lisp"
  "(problem :html :layout-shown)"
  "nil"
  ("output-target-failures: check-output-targets reports layout shown when it was not asked for, on each target"))
 ("check-output-targets never reports the marker tree's head"
  "src/checks.lisp"
  "(problem :marker-tree :head)"
  "nil"
  ("output-target-failures: check-output-targets reports targets that don't name the definition and the level or miss a change"))
 ("the elements are read a character off"
  "src/checks.lisp"
  "(length \" csd-kind-\")"
  "(length \" csd-kind\")"
  ("output-target-checks: every output target of the fixture shows what its description says"))
 ("the test of well formed HTML lets tags cross"
  "tests/output-targets.lisp"
  "(unless (equal (pop stack) name)"
  "(unless (progn (pop stack) t)"
  ("html-properties: the test of well formed HTML tells it from what is not"))
 ("check-output-targets hides the errors of its description"
  "src/checks.lisp"
  "(description (source-description base script))"
  "(description (ignore-errors (source-description base script)))"
  ("output-target-checks: check-output-targets checks its arguments"))
 ;;; The view of a merge.
 ("a change of edits of both sides is ours"
  "src/merge-view.lisp"
  "(cond ((rest found) :both)"
  "(cond ((rest found) :ours)"
  ("merge-description: a change made of edits of both sides is from both, and one the view makes with no edit is the merge's"))
 ("every change of one side is ours"
  "src/merge-view.lisp"
  "(found (first found))"
  "(found :ours)"
  ("merge-description: describe-merge names each change's side and each conflict, with both sides' lines"
   "merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-description: an edit both sides made is from both, and a merge with no conflict has none"))
 ("a change the view makes with no edit has no side"
  "src/merge-view.lisp"
  "                      (t :both)))))"
  "                      (t nil)))))"
  ("merge-description: a change made of edits of both sides is from both, and one the view makes with no edit is the merge's"))
 ("a change of layout the view makes is from both"
  "src/merge-view.lisp"
  "((eq (change-kind change) :layout) nil)"
  "((eq (change-kind change) :layout) :both)"
  ("merge-description: a change of layout the view makes with no edit has no side"))
 ("a conflict's sides are swapped"
  "src/merge-view.lisp"
  "(push (make-conflict-region (incf number) offset end kept (text ours) (text theirs))"
  "(push (make-conflict-region (incf number) offset end kept (text theirs) (text ours))"
  ("merge-description: describe-merge names each change's side and each conflict, with both sides' lines"
   "merge-target-checks: trials: the conflicts are where merge-source writes git's markers, and the HTML is well formed"
   "merge-description: a conflict where one side deleted the lines has no lines on that side"))
 ("the lines before a conflict are not counted"
  "src/merge-view.lisp"
  "(incf offset (code-point-length (text (second chunk))))"
  "(incf offset 0)"
  ("merge-description: describe-merge names each change's side and each conflict, with both sides' lines"
   "merge-description: the sides' conflicts are written where git's markers go, in the text merge-source writes"))
 ("a merge has no conflicts"
  "src/merge-view.lisp"
  "(and sides-texts
                                   (conflict-regions"
  "(and nil
                                   (conflict-regions"
  ("merge-description: describe-merge names each change's side and each conflict, with both sides' lines"
   "merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-description: a conflict on lines that hold no form, at the end of a text with no line end, and in an empty base"
   "merge-description: the sides' conflicts are written where git's markers go, in the text merge-source writes"
   "merge-description: a conflict where one side deleted the lines has no lines on that side"))
 ("the summary does not say which side"
  "src/merge-view.lisp"
  "(push (format nil \"~A from ~A\" (counted count \"change\" \"changes\") name) words)"
  "(push (counted count \"change\" \"changes\") words)"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"))
 ("the summary calls a conflict a clash"
  "src/merge-view.lisp"
  "(push (counted conflicts \"conflict\" \"conflicts\") words)"
  "(push (counted conflicts \"clash\" \"clashes\") words)"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"))
 ("the summary counts layout when not asked"
  "src/merge-view.lisp"
  "(when (and layout (plusp layouts))"
  "(when (plusp layouts)"
  ("merge-views: a change of layout is counted and shown only when asked"))
 ("a piece split in two starts its second half at the same place"
  "src/merge-view.lisp"
  "(list (subseq text index) marks (and base-start (+ base-start at))"
  "(list (subseq text index) marks (and base-start base-start)"
  ("merge-views: a conflict inside a string of many lines holds the string's form, and its hunk is numbered by its own line"))
 ("a line feed does not end a line"
  "src/merge-view.lisp"
  "(member (char text (1- (length text))) '(#\\Linefeed #\\Return))"
  "(member (char text (1- (length text))) '(#\\Return))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"))
 ("a conflict's kept pieces are in reverse"
  "src/merge-view.lisp"
  "(dolist (piece (funcall conflict-pieces region (reverse kept)))"
  "(dolist (piece (funcall conflict-pieces region kept))"
  ("merge-views: a conflict shows our empty side, and a deletion among its lines"))
 ("a conflict at the end of the text is not shown"
  "src/merge-view.lisp"
  "        ;; Conflicts at the end of the text.
        (loop while region"
  "        ;; Conflicts at the end of the text.
        (loop while nil"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-target-checks: trials: every output target shows every merge of random texts as its description says"))
 ("a move's number and side run together"
  "src/merge-view.lisp"
  "(format nil \"~D~@[ ~A~]\" number letter)"
  "(format nil \"~D~@[~A~]\" number letter)"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"))
 ("ours and theirs have each other's letter"
  "src/rendering.lisp"
  "(case side (:ours \"o\") (:theirs \"t\") (:both \"b\"))"
  "(case side (:ours \"t\") (:theirs \"o\") (:both \"b\"))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-views: render-merge-markers names each marker's side, and puts each conflict in place of its forms"))
 ("the kept lines are called the base"
  "src/merge-view.lisp"
  "(append (list (line \"[?~D kept~%\"))"
  "(append (list (line \"[?~D base~%\"))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-target-checks: every output target of the example merge shows what its description says"))
 ("our lines are called mine"
  "src/merge-view.lisp"
  "(list (line \"|?~D ours~%\"))"
  "(list (line \"|?~D mine~%\"))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-target-checks: every output target of the example merge shows what its description says"))
 ("a conflict's end has no question mark"
  "src/merge-view.lisp"
  "(list (line \"?~D]~%\"))"
  "(list (line \"~D]~%\"))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"
   "merge-target-checks: every output target of the example merge shows what its description says"))
 ("kept lines with no line end run into the next label"
  "src/merge-view.lisp"
  "                 (unless (equal (with-line-end (conflict-region-kept region))
                                (conflict-region-kept region))
                   (list (list (string #\\Linefeed) (list style) nil nil)))"
  "                 nil"
  ("merge-views: a conflict shows our empty side, and a deletion among its lines"))
 ("merge-changes gives no sides"
  "src/merge-view.lisp"
  ":record (change-record change) :side (change-side change)))"
  ":record (change-record change) :side nil))"
  ("merge-views: merge-changes lists the changes with their sides, and the conflict, in the order of the text"))
 ("merge-changes puts every conflict last"
  "src/merge-view.lisp"
  "(position (position-if (lambda (entry) (>= (car entry) (conflict-region-start region)))"
  "(position (position-if (lambda (entry) (< (car entry) 0))"
  ("merge-views: merge-changes puts a conflict before a change that comes after it"))
 ("the marker tree drops the forms no conflict holds"
  "src/merge-view.lisp"
  "                                          (push (list start objects) placed)"
  "                                          (push (list start '()) placed)"
  ("merge-views: render-merge-markers names each marker's side, and puts each conflict in place of its forms"))
 ("a conflict keeps only the first form its lines hold"
  "src/merge-view.lisp"
  "(append (first (marker-parts marker)) objects))"
  "(first (marker-parts marker)))"
  ("merge-views: a conflict whose lines hold two forms keeps both"))
 ("a conflict that holds no form is not shown in the marker tree"
  "src/merge-view.lisp"
  "                                (unless (gethash region markers)"
  "                                (unless t"
  ("merge-views: a conflict that holds no form is a marker of its own between the forms, and keeps nothing"))
 ("the marker tree of a merge is headed as a diff's"
  "src/merge-view.lisp"
  "        (list :merge
              :definition"
  "        (list :diff
              :definition"
  ("merge-views: render-merge-markers names each marker's side, and puts each conflict in place of its forms"
   "merge-target-checks: every output target of the example merge shows what its description says"))
 ("the kept lines' label links to theirs"
  "src/html.lisp"
  "(:kept :ours)
                                               (:ours :theirs)"
  "(:kept :theirs)
                                               (:ours :theirs)"
  ("merge-views: render-merge-html marks each change with its side, and links the parts of each conflict"
   "merge-target-checks: the HTML of the merge of the fixtures is the same on every implementation"))
 ("every part of a conflict takes the id of the kept lines"
  "src/html.lisp"
  "(write-escaped (conflict-id what part) stream)"
  "(write-escaped (conflict-id what :kept) stream)"
  ("merge-views: render-merge-html marks each change with its side, and links the parts of each conflict"
   "merge-target-checks: every output target of the example merge shows what its description says"))
 ("HTML gives no side"
  "src/html.lisp"
  "      (when (change-side change)
        (format stream \" data-side="
  "      (when nil
        (format stream \" data-side="
  ("merge-views: render-merge-html marks each change with its side, and links the parts of each conflict"))
 ("a label's link is closed as a span"
  "src/html.lisp"
  "(cond ((eq (car mark) :conflict-label) \"a\")"
  "(cond ((eq (car mark) :conflict-label) \"span\")"
  ("merge-views: render-merge-html marks each change with its side, and links the parts of each conflict"
   "merge-views: in HTML a side with no lines is its label alone"))
 ("the div of a merge is not marked as one"
  "src/merge-view.lisp"
  "(write-diff-head stream \"csd-diff csd-merge csd-inline\""
  "(write-diff-head stream \"csd-diff csd-inline\""
  ("merge-views: render-merge-html marks each change with its side, and links the parts of each conflict"
   "merge-views: render-merge-html makes a page, escapes the text, and checks its arguments"))
 ("render-merge-html makes no page"
  "src/merge-view.lisp"
  "      (when page
        (write-page-head stream title stylesheet))
      (write-diff-head stream \"csd-diff csd-merge"
  "      (when nil
        (write-page-head stream title stylesheet))
      (write-diff-head stream \"csd-diff csd-merge"
  ("merge-views: render-merge-html makes a page, escapes the text, and checks its arguments"))
 ("render-merge checks no options"
  "src/merge-view.lisp"
  "  (check-text-options :inline context 5)
  (let ((description (describe-merge base ours theirs)))"
  "  (let ((description (describe-merge base ours theirs)))"
  ("merge-views: render-merge writes to a stream and returns nil, and checks its arguments"))
 ("render-merge to a stream returns t"
  "src/merge-view.lisp"
  "(write-merge-text description out colour context layout)))
      (if stream
          (progn (render stream) nil)"
  "(write-merge-text description out colour context layout)))
      (if stream
          (progn (render stream) t)"
  ("merge-views: render-merge writes to a stream and returns nil, and checks its arguments"))
 ("render-merge-html checks no options"
  "src/merge-view.lisp"
  "  (check-html-options :inline context page stylesheet title id-prefix)"
  ""
  ("merge-views: render-merge-html makes a page, escapes the text, and checks its arguments"))
 ("check-merge-targets misses a marker tree's head"
  "src/merge-view.lisp"
  "(problem :marker-tree :head))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a text's head"
  "src/merge-view.lisp"
  "(problem :text :head))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses the ranges' head"
  "src/merge-view.lisp"
  "(problem :ranges :head))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses the HTML's head"
  "src/merge-view.lisp"
  "(problem :html :head))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a change the marker tree leaves out"
  "src/merge-view.lisp"
  "(problem :marker-tree :missing :change number))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a change the ranges leave out"
  "src/merge-view.lisp"
  "(problem :ranges :missing :change number))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds a target that leaves a conflict or a side out"
   "merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a change HTML leaves out"
  "src/merge-view.lisp"
  "(problem :html :missing :change number))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a change the text leaves out"
  "src/merge-view.lisp"
  "(problem :text :missing :change number)"
  "nil"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a conflict the marker tree leaves out"
  "src/merge-view.lisp"
  "(problem :marker-tree :missing :conflict n))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a conflict the text leaves out"
  "src/merge-view.lisp"
  "(problem :text :missing :conflict n))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds a target that leaves a conflict or a side out"
   "merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a conflict the ranges leave out"
  "src/merge-view.lisp"
  "(problem :ranges :missing :conflict n))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a conflict HTML leaves out"
  "src/merge-view.lisp"
  "(problem :html :missing :conflict n))))"
  "nil)))"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a conflict too many in the marker tree"
  "src/merge-view.lisp"
  "(problem :marker-tree :extra))"
  "nil)"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets misses a conflict too many in the ranges"
  "src/merge-view.lisp"
  "(problem :ranges :extra)))"
  "nil))"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("check-merge-targets lists its problems last first"
  "src/merge-view.lisp"
  "(problem :ranges :extra)))
    (nreverse problems)))"
  "(problem :ranges :extra)))
    problems))"
  ("merge-target-checks: check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"))
 ("merge-edits gives each side the other's name"
  "src/merge.lisp"
  "(:ours :ours)
                                     (:theirs :theirs)"
  "(:ours :theirs)
                                     (:theirs :ours)"
  ("merge-description: describe-merge names each change's side and each conflict, with both sides' lines"))
 ("nul matches only in lower case"
  "src/git.lisp"
  "(string-equal file \"nul\")"
  "(string= file \"nul\")"
  ("git-command: nul names a missing side only on Windows"))
 ("nul names a missing side everywhere"
  "src/git.lisp"
  "(and (intersection '(:win32 :windows :mswindows) *features*)
           (string-equal file \"nul\"))"
  "(string-equal file \"nul\")"
  ("git-command: nul names a missing side only on Windows"
   "git-command: on Windows git names that side nul, in any case, and elsewhere nul is a file"))
 ("a conflict's lines start with a question mark"
  "src/text.lisp"
  "          (:conflict \"\")))))"
  "          (:conflict \"?\")))))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"))
 ("a conflict is blue"
  "src/text.lisp"
  "((:conflict) 33))"
  "((:conflict) 34))"
  ("merge-views: render-merge shows hunks with context, a conflict in each, and colour"))
 ("a deletion has no side in the text"
  "src/text.lisp"
  "(:delete (format nil \"[-~@[~A ~]\" label))"
  "(:delete (format nil \"[-\"))"
  ("merge-views: render-merge marks each change with its side, and shows each conflict on lines of its own"))
 ("deleted layout has no side in the text"
  "src/text.lisp"
  "(layout (push (cons :delete (cdr style)) shown))"
  "(layout (push (cons :delete nil) shown))"
  ("merge-views: a change of layout is counted and shown only when asked"))
 ("a conflict marker names ours mine"
  "src/rendering.lisp"
  "(:conflict (format stream \"{?~D~{ ~S~} |ours ~A |theirs ~A}\""
  "(:conflict (format stream \"{?~D~{ ~S~} |mine ~A |theirs ~A}\""
  ("merge-views: render-merge-markers names each marker's side, and puts each conflict in place of its forms"))
 ("no marker has a side"
  "src/rendering.lisp"
  "(setf (marker-side marker) side))))"
  "(setf (marker-side marker) nil))))"
  ("merge-views: render-merge-markers names each marker's side, and puts each conflict in place of its forms"))
 ("the root of a merge's marker tree is built as a diff's"
  "src/rendering.lisp"
  "(if (and root-hook (eq occ root))"
  "(if nil"
  ("merge-views: render-merge-markers names each marker's side, and puts each conflict in place of its forms"))
 ("a change of a diff is ours"
  "src/description.lisp"
  "(number 0) kind level group record base target edits (side nil))"
  "(number 0) kind level group record base target edits (side :ours))"
  ("merge-description: a diff has no sides"
   "merge-views: a marker of a diff has no side and prints as before"))
 ("the merged text is the text with our side"
  "src/merge-view.lisp"
  "                              merged))))"
  "                              (if sides-texts (first sides-texts) merged)))))"
  ("merge-description: the merged text keeps the base where the sides conflict"))
 ("a merge's changes are a copy of its diff's"
  "src/merge-view.lisp"
  "  (description-changes (merge-description-diff description)))"
  "  (copy-list (description-changes (merge-description-diff description))))"
  ("merge-description: the description holds the diff from the base to the merged text"))
 ("a merge is described by a list"
  "src/merge-view.lisp"
  "(defstruct (merge-description (:conc-name merge-description-)"
  "(defstruct (merge-description (:type list) (:conc-name merge-description-)"
  ("merge-description: a merge is described by a merge-description, and each conflict by a conflict-region"))
 ("describe-merge takes a source that is not one as empty"
  "src/merge-view.lisp"
  "(merge-sources base ours theirs)
    (declare (ignore conflicts))"
  "(merge-sources base ours (if (characterp theirs) \"\" theirs))
    (declare (ignore conflicts))"
  ("merge-description: describe-merge checks its sources"))
 ("check-merge-targets hides the errors of its sources"
  "src/merge-view.lisp"
  "  (let* ((description (describe-merge base ours theirs))
         (definition (merge-description-definition description))"
  "  (let* ((description (handler-case (describe-merge base ours theirs)
                         (error () (return-from check-merge-targets nil))))
         (definition (merge-description-definition description))"
  ("merge-target-checks: check-merge-targets checks its sources"))
 ("an edit of both sides is marked o"
  "src/rendering.lisp"
  "(case side (:ours \"o\") (:theirs \"t\") (:both \"b\"))"
  "(case side (:ours \"o\") (:theirs \"t\") (:both \"o\"))"
  ("merge-views: an edit both sides made is marked b"))
 ("merge-changes lists layout when not asked"
  "src/merge-view.lisp"
  "(:layout (when layout (add"
  "(:layout (when t (add"
  ("merge-views: merge-changes lists layout only when asked"))
 ("layout both sides gave a node stays where its node is gone"
  "src/merge.lisp"
  "                             while gone"
  "                             while nil"
  ("merge-source: layout both sides gave a form gives way where the moves that keep the form conflict"))
 ("an exported reader has no documentation"
  "src/rendering.lisp"
  "(setf (documentation 'source-token-text 'function)
      \"The text of a SOURCE-TOKEN, as written.\")"
  "(setf (documentation 'source-token-text 'function) nil)"
  ("packages: every symbol the library exports has documentation"))
 ("a docstring names a feature of the plan"
  "src/conditions.lisp"
  "signalled with SIGNAL, it returns unless a handler transfers control.\"))"
  "signalled with SIGNAL, it returns unless a handler transfers control (F1.1).\"))"
  ("packages: no documentation of the library names a milestone, feature or decision of the plan"))
 ("the test of a name of the plan misses the word milestone"
  "tests/packages.lisp"
  "(search \"milestone\" text :test #'char-equal)"
  "nil"
  ("packages: the test of a name of the plan finds one and lets other words be"))
 ("the test of a name of the plan finds one inside a word"
  "tests/packages.lisp"
  "(or (zerop index)
                             (not (alphanumericp (char text (1- index)))))"
  "t"
  ("packages: the test of a name of the plan finds one and lets other words be"))
 ;;; Strings with an element type, and source files in ASCII.
 ("a cell of the text view is a string of the default element type"
  "src/text.lisp"
  "(make-string 1 :initial-element char :element-type 'character)"
  "(make-string 1 :initial-element char)"
  ("strings: every string the library and its tests build names its element type"))
 ("the text read by the source front end becomes a string of the default element type"
  "src/source.lisp"
  "(let* ((*text* (coerce text '(simple-array character (*))))"
  "(let* ((*text* (coerce text 'simple-string))"
  ("strings: every string the library and its tests build names its element type"))
 ("the page of HTML is written to a string of the default element type"
  "src/html.lisp"
  "(with-output-to-string (out nil :element-type 'character)"
  "(with-output-to-string (out)"
  ("strings: every string the library and its tests build names its element type"))
 ("what the git command prints is kept in a stream of the default element type"
  "bin/git-diff.lisp"
  "(output (make-string-output-stream :element-type 'character))"
  "(output (make-string-output-stream))"
  ("strings: every string the library and its tests build names its element type"))
 ("the generators build a string of the default element type"
  "tests/generators/source.lisp"
  "(coerce (nreverse characters) '(vector character))"
  "(coerce (nreverse characters) 'string)"
  ("strings: every string the library and its tests build names its element type"))
 ("a file of the library has a character that is not ASCII"
  "src/nodes.lisp"
  ";;;; information."
  ";;;; information.  ¶"
  ("strings: every file compiled to run the library and its tests is ASCII"))
 ("a test writes a lambda as itself"
  "tests/merge.lisp"
  "(string-of-code-points #x3BB)"
  "\"λ\""
  ("strings: every file compiled to run the library and its tests is ASCII"))
 ("the name of a symbol keeps its package"
  "tests/strings.lisp"
  "(1+ (or (position #\\: label :from-end t) -1))"
  "0"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("the name of a symbol keeps its case"
  "tests/strings.lisp"
  "(string-downcase (subseq label"
  "(identity (subseq label"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("any symbol counts as the keyword :element-type"
  "tests/strings.lisp"
  "(string-equal (node-label child) \":element-type\")"
  "t"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("with-output-to-string is taken to have a list of bindings"
  "tests/strings.lisp"
  "(> (length children) 1)"
  "t"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("the type given to coerce is looked for in the wrong place"
  "tests/strings.lisp"
  "(\"coerce\" . 2)"
  "(\"coerce\" . 1)"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("simple-string is not taken as a type of the default element type"
  "tests/strings.lisp"
  "'(\"string\" \"simple-string\" \"base-string\""
  "'(\"string\" \"base-string\""
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("a call with too few arguments is taken to have the type"
  "tests/strings.lisp"
  "(> (length children) place)"
  "t"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("the search looks at top-level forms only"
  "tests/strings.lisp"
  "(map nil #'walk (node-children node))"
  "nil"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("the search gives where a form starts in characters, not its line"
  "tests/strings.lisp"
  "(push (third (node-source-range node)) lines)"
  "(push (first (node-source-range node)) lines)"
  ("strings: the search for strings of the default element type finds each kind and lets the others be"))
 ("the check of a file's octets lets Latin-1 through"
  "tests/strings.lisp"
  "(< octet 128)"
  "(< octet 256)"
  ("strings: the check of a file's octets tells ASCII from other text"))

 ;;; Strings built through apply or funcall, and by merge.
 ("join in the generators builds its string through apply with the default element type"
  "tests/generators/source.lisp"
  "(apply #'concatenate '(vector character) strings)"
  "(apply #'concatenate 'string strings)"
  ("strings: every string the library and its tests build names its element type"))
 ("the search does not look through funcall"
  "tests/strings.lisp"
  "'(\"apply\" \"funcall\")"
  "'(\"apply\")"
  ("strings: the search finds strings built through apply or funcall, and by merge"))
 ("the search does not move past the function given to apply"
  "tests/strings.lisp"
  "(shift (if through 1 0))"
  "(shift 0)"
  ("strings: the search finds strings built through apply or funcall, and by merge"))
 ("the search takes only #'name as a function given to apply"
  "tests/strings.lisp"
  "'(:function :quote)"
  "'(:function)"
  ("strings: the search finds strings built through apply or funcall, and by merge"))
 ("apply with no arguments is taken to name a function"
  "tests/strings.lisp"
  "(>= (length children) 2)"
  "t"
  ("strings: the search finds strings built through apply or funcall, and by merge"))
 ("the type given to merge is looked for in the wrong place"
  "tests/strings.lisp"
  "(\"merge\" . 1)"
  "(\"merge\" . 2)"
  ("strings: the search finds strings built through apply or funcall, and by merge"))
 ;;; Line ends read alike in the tests.
 ("same-text-p reads CR LF as two line ends"
  "tests/support.lisp"
  "                 (incf index))))))))"
  "                 nil)))))))"
  ("strings: same-text-p reads CR LF and a CR alone as LF, and tells other text apart"))
 ("same-text-p takes any character after a CR as its LF"
  "tests/support.lisp"
  "(char= (char text (1+ index)) #\\Linefeed)"
  "t"
  ("strings: same-text-p reads CR LF and a CR alone as LF, and tells other text apart"))
 ("same-text-p keeps a CR alone"
  "tests/support.lisp"
  "               (write-char #\\Linefeed out)"
  "               (write-char char out)"
  ("strings: same-text-p reads CR LF and a CR alone as LF, and tells other text apart"))
 ("same-text-p takes any two texts as the same"
  "tests/support.lisp"
  "(string= (lf-line-ends one) (lf-line-ends other))"
  "t"
  ("strings: same-text-p reads CR LF and a CR alone as LF, and tells other text apart")))

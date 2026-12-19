;;;; tests/merge-view.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of a merge on the output targets: DESCRIBE-MERGE, the four
;;;; views of a merge made from it, and CHECK-MERGE-TARGETS.

(in-package #:cl-structural-diff/tests)

(defparameter *merge-base*
  (lines "(defun area (r)" "  (* pi r r))" "" "(defun perimeter (r)" "  (* 2 pi r))" "" "(defun f (x) (+ x 1))")
  "The base of the example merge: ours moves perimeter up and changes f,
theirs renames r in area and changes f too, which conflicts.")

(defparameter *merge-ours*
  (lines "(defun perimeter (r)" "  (* 2 pi r))" "" "(defun area (r)" "  (* pi r r))" "" "(defun f (x) (+ x 2))"))

(defparameter *merge-theirs*
  (lines "(defun area (radius)" "  (* pi radius radius))" "" "(defun perimeter (r)" "  (* 2 pi r))" ""
         "(defun f (x) (+ x 3))"))

(defun example-merge (function &rest keys)
  (apply function *merge-base* *merge-ours* *merge-theirs* keys))

(defun flat (object)
  "OBJECT printed on one line."
  (let ((*print-pretty* nil))
    (prin1-to-string object)))

(defun with-git-markers (description)
  "The merged text of the merge DESCRIPTION with each conflict written as
MERGE-SOURCE writes it: between git's markers, or, where both sides have
the same lines, as those lines."
  (let ((merged (merge-description-merged description))
        (at 0))
    (with-output-to-string (out nil :element-type 'character)
      (flet ((index (offset) (cl-structural-diff/merge::string-at merged offset)))
        (dolist (region (merge-description-conflicts description))
          (write-string merged out :start (index at) :end (index (conflict-region-start region)))
          (if (string= (conflict-region-ours region) (conflict-region-theirs region))
              (write-string (conflict-region-ours region) out)
              (format out "<<<<<<< ours~%~A=======~%~A>>>>>>> theirs~%"
                      (cl-structural-diff/merge::with-line-end (conflict-region-ours region))
                      (cl-structural-diff/merge::with-line-end (conflict-region-theirs region))))
          (setf at (conflict-region-end region)))
        (write-string merged out :start (index at))))))

(defun random-merge-sides (rng size)
  "Three texts of source: a random base of at most SIZE nodes, and two
sides, each the base after up to four random edits."
  (let ((base (random-source rng size)))
    (flet ((side ()
             (let ((side base))
               (dotimes (i (rng-below rng 5) side)
                 (setf side (cl-structural-diff/generators::mutate rng side nil))))))
      (let* ((ours (side))
             (theirs (side)))
        (values (source-text base) (source-text ours) (source-text theirs))))))

(define-group merge-description
  (check "describe-merge names each change's side and each conflict, with both sides' lines"
         (let ((description (example-merge #'describe-merge)))
           (equal (list (merge-description-definition description)
                        (merge-description-level description)
                        (mapcar (lambda (change) (list (change-kind change) (change-side change)))
                                (remove :layout (merge-description-changes description) :key #'change-kind))
                        (mapcar (lambda (region)
                                  (list (conflict-region-number region) (conflict-region-start region)
                                        (conflict-region-end region) (conflict-region-kept region)
                                        (conflict-region-ours region) (conflict-region-theirs region)))
                                (merge-description-conflicts description)))
                  (list :common-lisp 1
                        '((:move :ours) (:replace :theirs) (:replace :theirs) (:replace :theirs))
                        (list (list 1 82 104 (lines "(defun f (x) (+ x 1))") (lines "(defun f (x) (+ x 2))")
                                    (lines "(defun f (x) (+ x 3))")))))))
  (check "a merge is described by a merge-description, and each conflict by a conflict-region"
         (let ((description (example-merge #'describe-merge)))
           (all-true (typep description 'merge-description)
                     (every (lambda (region) (typep region 'conflict-region))
                            (merge-description-conflicts description)))))
  (check "the merged text keeps the base where the sides conflict"
         (string= (merge-description-merged (example-merge #'describe-merge))
                  (lines "(defun perimeter (r)" "  (* 2 pi r))" "" "(defun area (radius)"
                         "  (* pi radius radius))" "" "(defun f (x) (+ x 1))")))
  (check "the description holds the diff from the base to the merged text"
         (let ((description (example-merge #'describe-merge)))
           (eq (merge-description-changes description)
               (description-changes (merge-description-diff description)))))
  (check "an edit both sides made is from both, and a merge with no conflict has none"
         (let ((description (describe-merge "(a 1)" "(a 2)" "(a 2)")))
           (equal (list (mapcar #'change-side (merge-description-changes description))
                        (merge-description-conflicts description)
                        (merge-description-merged description))
                  '((:both) nil "(a 2)"))))
  (check "a change of layout the view makes with no edit has no side"
         (equal (mapcar (lambda (change) (list (change-kind change) (change-side change)))
                        (merge-description-changes
                         (describe-merge (lines "(f 1)" "(g)") (lines "(f 2)") (lines "(f 3)"))))
                '((:layout nil) (:delete :both))))
  (check "a diff has no sides"
         (equal (mapcar #'change-side (description-changes (describe-diff "(a 1)" (diff-source "(a 1)" "(a 2)"))))
                '(nil)))
  (check "a change made of edits of both sides is from both, and one the view makes with no edit is the merge's"
         (flet ((sides (seed size)
                  (multiple-value-bind (base ours theirs) (random-merge-sides (make-rng seed) size)
                    (let ((changes (merge-description-changes (quietly #'describe-merge base ours theirs))))
                      (list (some (lambda (change)
                                    (and (eq (change-kind change) :unwrap)
                                         (eq (change-side change) :both)))
                                  changes)
                            (some (lambda (change)
                                    (and (null (cl-structural-diff/rendering::change-edits change))
                                         (not (eq (change-kind change) :layout))
                                         (change-side change)))
                                  changes))))))
           ;; Two merges the generator makes from these seeds: in the
           ;; first an unwrap is our delete with their moves, and in the
           ;; second the view puts in the dot of a dotted list.
           (equal (list (first (sides 5045 25)) (second (sides 745 20))) '(t :both))))
  (check "a conflict on lines that hold no form, at the end of a text with no line end, and in an empty base"
         (equal (list (mapcar #'conflict-region-kept
                              (merge-description-conflicts
                               (describe-merge (lines "(f)" ";; c" "(g)") (lines "(f)" ";; d" "(g)")
                                               (lines "(f)" ";; e" "(g)"))))
                      (mapcar (lambda (region) (list (conflict-region-kept region) (conflict-region-ours region)))
                              (merge-description-conflicts (describe-merge "(f 1 2)" "(f 3 2)" "(f 4 2)")))
                      (mapcar (lambda (region) (list (conflict-region-start region) (conflict-region-end region)
                                                     (conflict-region-ours region)))
                              (merge-description-conflicts (describe-merge "" "(a)" "(b)"))))
                '((";; c
") (("(f 1 2)" "(f 3 2)")) ((0 0 "(a)")))))
  (check "the sides' conflicts are written where git's markers go, in the text merge-source writes"
         (every (lambda (sides)
                  (string= (with-git-markers (apply #'describe-merge sides))
                           (apply #'merge-source sides)))
                (list (list *merge-base* *merge-ours* *merge-theirs*)
                      (list "(f 1 2)" "(f 3 2)" "(f 4 2)")
                      (list "" "(a)" "(b)")
                      (list (lines "(f)" ";; c" "(g)") (lines "(f)" ";; d" "(g)") (lines "(f)" ";; e" "(g)")))))
  (check "a conflict where one side deleted the lines has no lines on that side"
         ;; Our side also took away the line end after the form, which
         ;; conflicts with nothing and is taken.
         (equal (mapcar (lambda (region)
                          (list (conflict-region-kept region) (conflict-region-ours region)
                                (conflict-region-theirs region)))
                        (merge-description-conflicts (describe-merge (lines "(f 1)") "" (lines "(f 2)"))))
                '(("(f 1)" "" "(f 2)"))))
  (check "describe-merge checks its sources"
         (equal (list (type-error-datum-of (lambda () (describe-merge 1 "(a)" "(a)")))
                      (type-error-datum-of (lambda () (describe-merge "(a)" :b "(a)")))
                      (type-error-datum-of (lambda () (describe-merge "(a)" "(a)" #\c))))
                '(1 :b #\c))))

(define-group merge-views
  (check "render-merge marks each change with its side, and shows each conflict on lines of its own"
         (string= (example-merge #'render-merge :context nil)
                  (lines "Merged as Common Lisp at level 1 (layout): 1 change from ours, 3 changes from theirs and 1 conflict."
                         "{>1 o (defun perimeter (r)" "  (* 2 pi r))>}" ""
                         "(defun area ([-t r-]{+t radius+})"
                         "  (* pi [-t r-]{+t radius+} [-t r-]{+t radius+}))" ""
                         "[<1 o (defun perimeter (r)" "  (* 2 pi r))<]" ""
                         "[?1 kept" "(defun f (x) (+ x 1))" "|?1 ours" "(defun f (x) (+ x 2))"
                         "|?1 theirs" "(defun f (x) (+ x 3))" "?1]")))
  (check "render-merge shows hunks with context, a conflict in each, and colour"
         (let ((text (render-merge (lines "(a)" "(b)" "(c)" "(d)" "(e)" "(f 1)")
                                   (lines "(a)" "(b)" "(c)" "(d)" "(e)" "(f 2)")
                                   (lines "(a)" "(b)" "(c)" "(d)" "(e)" "(f 3)")
                                   :context 1))
               (colour (render-merge "(f 1)" "(f 2)" "(f 3)" :colour t)))
           (all-true (string= text (lines "Merged as Common Lisp at level 1 (layout): 1 conflict."
                                          "@@ -5,2 +5,2 @@" "(e)" "[?1 kept" "(f 1)" "|?1 ours" "(f 2)"
                                          "|?1 theirs" "(f 3)" "?1]"))
                     (search (format nil "~C[33m[?1 kept" (code-char 27)) colour)
                     (eq nil (search "[-" colour)))))
  (check "a conflict shows our empty side, and a deletion among its lines"
         (equal (list (render-merge (lines "(f 1)") "" (lines "(f 2)") :context nil)
                      (render-merge (lines "(f 1)" "" "(g)") (lines "(f 2)" "") (lines "(f 3)" "") :context nil))
                (list (lines "Merged as Common Lisp at level 1 (layout): 1 conflict."
                             "[?1 kept" "(f 1)" "|?1 ours" "|?1 theirs" "(f 2)" "?1]")
                      (lines "Merged as Common Lisp at level 1 (layout): 1 change from both and 1 conflict."
                             "[?1 kept" "(f 1)" "" "[-b (g)-]" "|?1 ours" "(f 2)" "|?1 theirs" "(f 3)" "?1]" ""))))
  (check "in HTML a side with no lines is its label alone"
         (let ((page (render-merge-html (lines "(f 1)") "" (lines "(f 2)") :page nil)))
           (all-true (search "href=\"#csd-x1-theirs\" data-conflict=\"1\">|?1 ours
</a></span><span class=\"csd-conflict csd-conflict-theirs\"" page)
                     (well-formed-p page))))
  (check "a change of layout is counted and shown only when asked"
         (equal (list (render-merge "(a  1)" "(a 1)" "(a  1)")
                      (render-merge "(a  1)" "(a 1)" "(a  1)" :layout t))
                (list (lines "Merged as Common Lisp at level 1 (layout): no changes.")
                      (lines "Merged as Common Lisp at level 1 (layout): 1 change of layout."
                             "@@ -1,1 +1,1 @@" "(a[-o   -]{+o  +}1)"))))
  (check "an edit both sides made is marked b"
         (search "[-b 1-]{+b 2+}" (render-merge "(a 1)" "(a 2)" "(a 2)" :context nil)))
  (check "render-merge writes to a stream and returns nil, and checks its arguments"
         (equal (list (let ((value :none))
                        (list (with-output-to-string (out nil :element-type 'character)
                                (setf value (render-merge "(a)" "(a)" "(a)" :stream out)))
                              value))
                      (type-error-datum-of (lambda () (render-merge "(a)" "(a)" "(a)" :context -1)))
                      (type-error-datum-of (lambda () (render-merge 7 "(a)" "(a)"))))
                (list (list (lines "Merged as Common Lisp at level 1 (layout): no changes.") nil) -1 7)))
  (check "render-merge-markers names each marker's side, and puts each conflict in place of its forms"
         (let ((tree (example-merge #'render-merge-markers)))
           (equal (list (ldiff tree (nthcdr 5 tree))
                        (flat (getf (rest tree) :tree))
                        (let ((sides '()))
                          (cl-structural-diff/rendering::walk-markers
                           (getf (rest tree) :tree) (lambda (marker) (push (marker-side marker) sides)))
                          (nreverse sides)))
                  (list '(:merge :definition :common-lisp :level 1)
                        "({>1o (defun perimeter (r) (* 2 pi r))} (defun area ({t r => radius}) (* pi {t r => radius} {t r => radius})) {<1o (defun perimeter (r) (* 2 pi r))} {?1 (defun f (x) (+ x 1)) |ours (defun f (x) (+ x 2)) |theirs (defun f (x) (+ x 3))})"
                        '(:ours :theirs :theirs :theirs :ours nil)))))
  (check "a conflict that holds no form is a marker of its own between the forms, and keeps nothing"
         (string= (flat (getf (rest (render-merge-markers (lines "(f)" ";; c" "(g)") (lines "(f)" ";; d" "(g)")
                                                     (lines "(f)" ";; e" "(g)")))
                                     :tree))
                  "((f) {?1 |ours ;; d |theirs ;; e} (g))"))
  (check "a conflict whose lines hold two forms keeps both"
         (string= (flat (getf (rest (render-merge-markers (lines "(f 1) (g 1)" "(h)") (lines "(f 2) (g 2)" "(h)")
                                                          (lines "(f 3) (g 3)" "(h)")))
                              :tree))
                  "({?1 (f 1) (g 1) |ours (f 2) (g 2) |theirs (f 3) (g 3)} (h))"))
  (check "a conflict inside a string of many lines holds the string's form, and its hunk is numbered by its own line"
         (let ((base (lines "(a 0)" "(f \"a" "b" "c\")" "(g)"))
               (ours (lines "(a 9)" "(f \"a" "b" "x\")" "(g)"))
               (theirs (lines "(a 0)" "(f \"a" "b" "y\")" "(g)")))
           (equal (list (flat (getf (rest (render-merge-markers base ours theirs)) :tree))
                        (render-merge base ours theirs :context 0))
                  (list (format nil "((a {o 0 => 9}) {?1 (f \"a~%b~%c\") |ours x\") |theirs y\")} (g))")
                        (lines "Merged as Common Lisp at level 1 (layout): 1 change from ours and 1 conflict."
                               "@@ -1,1 +1,1 @@" "(a [-o 0-]{+o 9+})"
                               "@@ -4,1 +4,1 @@" "[?1 kept" "c\")" "|?1 ours" "x\")" "|?1 theirs" "y\")" "?1]")))))
  (check "a marker of a diff has no side and prints as before"
         (string= (flat (getf (rest (render-markers "(a 1)" (diff-source "(a 1)" "(a 2)"))) :tree))
                  "((a {1 => 2}))"))
  (check "merge-changes lists the changes with their sides, and the conflict, in the order of the text"
         (multiple-value-bind (entries head) (example-merge #'merge-changes)
           (equal (list head
                        (mapcar (lambda (entry) (list (getf entry :kind) (getf entry :side) (getf entry :target)))
                                entries)
                        (getf (car (last entries)) :ours))
                  (list '(:definition :common-lisp :level 1)
                        '((:move :ours (0 34 1 0 2 13)) (:replace :theirs (49 55 4 13 4 19))
                          (:replace :theirs (65 71 5 8 5 14)) (:replace :theirs (72 78 5 15 5 21))
                          (:conflict nil (82 104 7 0 8 0)))
                        (lines "(defun f (x) (+ x 2))")))))
  (check "merge-changes puts a conflict before a change that comes after it"
         (equal (mapcar (lambda (entry) (getf entry :kind))
                        (merge-changes (lines "(f 1)" "(g)") (lines "(f 2)") (lines "(f 3)")))
                '(:conflict :delete)))
  (check "merge-changes lists layout only when asked"
         (equal (list (merge-changes "(a  1)" "(a 1)" "(a  1)")
                      (mapcar (lambda (entry) (getf entry :kind)) (merge-changes "(a  1)" "(a 1)" "(a  1)" :layout t)))
                '(nil (:layout))))
  (check "render-merge-html marks each change with its side, and links the parts of each conflict"
         (let ((page (example-merge #'render-merge-html :page nil)))
           (all-true (starts-with-p "<div class=\"csd-diff csd-merge csd-inline\" data-definition=\"common-lisp\" data-level=\"1\">" page)
                     (search "data-side=\"ours\"" page)
                     (search "data-side=\"theirs\"" page)
                     (search "<span class=\"csd-conflict csd-conflict-kept\" id=\"csd-x1-kept\" data-conflict=\"1\"><a class=\"csd-conflict-label\" href=\"#csd-x1-ours\" data-conflict=\"1\">[?1 kept" page)
                     (search "id=\"csd-x1-ours\" data-conflict=\"1\"><a class=\"csd-conflict-label\" href=\"#csd-x1-theirs\"" page)
                     (search "id=\"csd-x1-theirs\" data-conflict=\"1\"><a class=\"csd-conflict-label\" href=\"#csd-x1-kept\"" page)
                     (well-formed-p page))))
  (check "render-merge-html makes a page, escapes the text, and checks its arguments"
         (let ((page (render-merge-html "(f \"<a>\")" "(f \"<b>\")" "(f \"<c>\")" :title "x & y" :id-prefix "m")))
           (all-true (starts-with-p "<!DOCTYPE html>" page)
                     (search "<title>x &amp; y</title>" page)
                     (search "&lt;b&gt;" page)
                     (eq nil (search "<b>" page))
                     (search "id=\"m-x1-kept\"" page)
                     (well-formed-p page)
                     (equal (list (type-error-datum-of (lambda () (render-merge-html "(a)" "(a)" "(a)" :page 3)))
                                  (with-output-to-string (out nil :element-type 'character)
                                    (render-merge-html "(a)" "(a)" "(a)" :stream out :page nil
                                                                         :context nil)))
                            (list 3 (format nil "<div class=\"csd-diff csd-merge csd-inline\" data-definition=\"common-lisp\" data-level=\"1\">~%<p class=\"csd-head\">Merged as Common Lisp at level 1 (layout): no changes.</p>~%<div class=\"csd-hunk\"><pre class=\"csd-text\">(a)</pre></div>~%</div>~%")))))))

(define-group merge-target-checks
  (check "the HTML of the merge of the fixtures is the same on every implementation"
         (same-text-p (render-merge-html (fixture-text "tests/fixtures/merge-base.lisp")
                                          (fixture-text "tests/fixtures/merge-ours.lisp")
                                          (fixture-text "tests/fixtures/merge-theirs.lisp")
                                          :title "merge-ours.lisp and merge-theirs.lisp")
                       (fixture-text "tests/fixtures/merge-html-expected.html")))
  (check "every output target of the example merge shows what its description says"
         (equal (list (example-merge #'check-merge-targets) (example-merge #'check-merge-targets :layout t))
                '(nil nil)))
  (check "check-merge-targets finds a target that leaves a conflict or a side out"
         (equal (list (example-merge #'check-merge-targets
                                     :text (lambda (&rest arguments)
                                             (let ((text (apply #'render-merge arguments)))
                                               (subseq text 0 (search "[?1 kept" text)))))
                      (example-merge #'check-merge-targets
                                     :ranges (lambda (&rest arguments)
                                               (multiple-value-bind (entries head) (apply #'merge-changes arguments)
                                                 (values (mapcar (lambda (entry)
                                                                   (if (getf entry :side)
                                                                       (append (list :side :both) entry)
                                                                       entry))
                                                                 entries)
                                                         head)))))
                '(((:target :text :change nil :conflict 1 :problem :missing))
                  ((:target :ranges :change 1 :conflict nil :problem :missing)
                   (:target :ranges :change 3 :conflict nil :problem :missing)
                   (:target :ranges :change 4 :conflict nil :problem :missing)
                   (:target :ranges :change 5 :conflict nil :problem :missing)))))
  (check "check-merge-targets finds every target that leaves the head, a change or a conflict out, or adds one"
         (flet ((problems (&rest targets)
                  (mapcar (lambda (problem) (list (getf problem :target) (getf problem :problem)))
                          (apply #'check-merge-targets *merge-base* *merge-ours* *merge-theirs* targets))))
           (equal (list (problems :markers (lambda (&rest arguments)
                                             (declare (ignore arguments))
                                             (list :merge :definition nil :level 1 :tree '()))
                                  :text (lambda (&rest arguments)
                                          (declare (ignore arguments))
                                          (format nil "Merged.~%"))
                                  :ranges (lambda (&rest arguments)
                                            (declare (ignore arguments))
                                            (values '() '(:definition nil :level 1)))
                                  :html (lambda (&rest arguments)
                                          (declare (ignore arguments))
                                          "<div></div>"))
                        (problems :markers (lambda (&rest arguments)
                                             (let ((tree (apply #'render-merge-markers arguments)))
                                               (append tree (list (car (last (getf (rest tree) :tree)))))))
                                  :ranges (lambda (&rest arguments)
                                            (multiple-value-bind (entries head) (apply #'merge-changes arguments)
                                              (values (append entries (last entries)) head)))))
                  '(((:marker-tree :head) (:text :head) (:ranges :head) (:html :head)
                     (:marker-tree :missing) (:ranges :missing) (:html :missing) (:text :missing)
                     (:marker-tree :missing) (:ranges :missing) (:html :missing) (:text :missing)
                     (:marker-tree :missing) (:ranges :missing) (:html :missing) (:text :missing)
                     (:marker-tree :missing) (:ranges :missing) (:html :missing) (:text :missing)
                     (:marker-tree :missing) (:text :missing) (:ranges :missing) (:html :missing))
                    ((:marker-tree :extra) (:ranges :extra))))))
  (check "check-merge-targets checks its sources"
         (eql (type-error-datum-of (lambda () (check-merge-targets 1 "(a)" "(a)"))) 1))
  (check-trials "trials: every output target shows every merge of random texts as its description says"
      (rng size :count 120 :max-size 25)
    (multiple-value-bind (base ours theirs) (random-merge-sides rng size)
      (equal (list (quietly #'check-merge-targets base ours theirs)
                   (quietly #'check-merge-targets base ours theirs :layout t))
             '(nil nil))))
  (check-trials "trials: the conflicts are where merge-source writes git's markers, and the HTML is well formed"
      (rng size :count 120 :max-size 25)
    (multiple-value-bind (base ours theirs) (random-merge-sides rng size)
      (let ((description (quietly #'describe-merge base ours theirs)))
        (all-true (string= (with-git-markers description) (quietly #'merge-source base ours theirs))
                  (well-formed-p (quietly #'render-merge-html base ours theirs :layout t)))))))

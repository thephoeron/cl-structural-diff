;;;; tests/tools/diff-corpus.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The source diff over real changes: the files of a seeded sample of
;;;; Quicklisp projects as they were in one dist and as they are in a later
;;;; one, read as data and never loaded.
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/diff-corpus.lisp \
;;;;        [count [seed]]
;;;;
;;;; It takes the latest Quicklisp dist and the one before it, keeps the
;;;; projects whose release changed between the two, and draws COUNT of
;;;; them (100 by default) with the test harness's generator seeded with
;;;; SEED (20261218 by default).  It downloads and unpacks both archives of
;;;; each into .corpus/, with their MD5 checked, and pairs the files of
;;;; Lisp source that have the same path in both.  For each pair whose text
;;;; changed and that is UTF-8 on both sides, it diffs the two with
;;;; DIFF-SOURCE, checks that PATCH-SOURCE makes the newer text of the
;;;; older exactly, that the plain inline view gives both texts back once
;;;; its marks are taken out (where neither text holds a bracket or a mark
;;;; that would make that uncertain), that the HTML of the inline view is
;;;; well formed and gives both texts back once its tags are taken out and
;;;; its references read, and that SOURCE-CHANGES runs, and it times the
;;;; diff.  It prints the counts, the edits by kind, the times, and
;;;; every pair that failed.  It exits with status 0 only when every pair
;;;; passed.
;;;;
;;;; Like round-trip-corpus.lisp, it runs on SBCL only, needs curl, tar and
;;;; a network, and keeps the archives in .corpus/, which git ignores.

(load (merge-pathnames "quicklisp.lisp" *load-truename*))
(in-package #:cl-structural-diff/corpus)

(defparameter *marks* '("[" "{" "-]" "+}" "<]" ">}" "&]" "&}")
  "Texts that a mark of the plain inline view starts with or ends with.
The opening brackets stand alone because a deleted [ or an inserted { just
before its closing mark reads as a mark too, so that the view of a text
that holds either cannot be taken apart with certainty.")

(defun strip-view (view side)
  "The text of SIDE, :BASE or :TARGET, in VIEW, a plain inline view."
  (let ((out (make-string-output-stream))
        (stack '())
        (i 0)
        (n (length view)))
    (flet ((at (mark)
             (and (<= (+ i (length mark)) n) (string= mark view :start2 i :end2 (+ i (length mark))))))
      (loop while (< i n)
            do (cond ((or (at "[-") (at "[&")) (push :base stack) (incf i 2))
                     ((or (at "{+") (at "{&")) (push :target stack) (incf i 2))
                     ((and (or (at "[<") (at "{>")) (< (+ i 2) n) (digit-char-p (char view (+ i 2))))
                      (push (if (at "[<") :base :target) stack)
                      (incf i 2)
                      (loop while (digit-char-p (char view i)) do (incf i))
                      (incf i))
                     ((or (at "-]") (at "+}") (at "<]") (at ">}") (at "&]") (at "&}"))
                      (pop stack)
                      (incf i 2))
                     (t
                      (unless (member (if (eq side :base) :target :base) stack)
                        (write-char (char view i) out))
                      (incf i)))))
    (get-output-stream-string out)))

(defun after-head (view)
  "VIEW, a text view, without its first line, which names the definition
and the level."
  (subseq view (1+ (position #\Newline view))))

(defun html-sides (html)
  "Two values, the texts of the base and the target in HTML, the HTML of an
inline view with no context, or NIL when it is not well formed: every
element closed in the order it was opened, no < or > outside a tag, and
every & starting a reference."
  (let ((base (make-string-output-stream))
        (target (make-string-output-stream))
        (stack '())
        (start (search "<pre class=\"csd-text\">" html))
        (end (search "</pre>" html :from-end t)))
    (when (null start)
      (return-from html-sides (values "" "")))
    (let ((i (+ start (length "<pre class=\"csd-text\">"))))
      (flet ((emit (char)
               (unless (member :target stack) (write-char char base))
               (unless (member :base stack) (write-char char target))))
        (loop while (< i end)
              do (let ((char (char html i)))
                   (case char
                     (#\<
                      (let* ((close (position #\> html :start i))
                             (tag (and close (subseq html (1+ i) close))))
                        (when (or (null close) (find #\< tag))
                          (return-from html-sides nil))
                        (cond ((string= tag "/del") (unless (eq (pop stack) :base)
                                                      (return-from html-sides nil)))
                              ((string= tag "/ins") (unless (eq (pop stack) :target)
                                                      (return-from html-sides nil)))
                              ((string= tag "/a") (unless (eq (pop stack) :link)
                                                    (return-from html-sides nil)))
                              ((eql 0 (search "del " tag)) (push :base stack))
                              ((eql 0 (search "ins " tag)) (push :target stack))
                              ((eql 0 (search "a " tag)) (push :link stack))
                              (t (return-from html-sides nil)))
                        (setf i (1+ close))))
                     (#\> (return-from html-sides nil))
                     (#\&
                      (let* ((semi (position #\; html :start i))
                             (name (and semi (subseq html (1+ i) semi))))
                        (emit (cond ((null name) (return-from html-sides nil))
                                    ((string= name "amp") #\&)
                                    ((string= name "lt") #\<)
                                    ((string= name "gt") #\>)
                                    ((string= name "quot") #\")
                                    ((string= name "#39") #\')
                                    ((and (> (length name) 2) (string= name "#x" :end1 2))
                                     (code-char (parse-integer name :start 2 :radix 16)))
                                    (t (return-from html-sides nil))))
                        (setf i (1+ semi))))
                     (t (unless (member :link stack) (emit char))
                        (incf i)))))))
    (and (null stack)
         (values (get-output-stream-string base) (get-output-stream-string target)))))

(defun relative-files (directory)
  "The files of Lisp source under DIRECTORY, as a table from their paths
below it to their pathnames."
  (let ((table (make-hash-table :test 'equal)))
    (dolist (file (source-files directory) table)
      (setf (gethash (enough-namestring file directory) table) file))))

(defun file-octets (pathname)
  (with-open-file (in pathname :element-type '(unsigned-byte 8))
    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence octets in)
      octets)))

(defun main ()
  (let* ((count (argument 0 100))
         (seed (argument 1 20261218))
         (versions (versions))
         (new (car (last versions)))
         (old (car (last versions 2)))
         (pairs 0) (same 0) (not-utf-8 0) (compared 0) (viewed 0) (html 0) (passed 0)
         (edits (make-hash-table))
         (times '())
         (failures '())
         (start (get-internal-real-time)))
    (let* ((old-releases (releases-of (second old)))
           (new-releases (releases-of (second new)))
           (changed (remove-if-not (lambda (release)
                                     (let ((before (find (first release) old-releases
                                                         :key #'first :test #'string=)))
                                       (and before (string/= (sixth before) (sixth release)))))
                                   new-releases))
           (chosen (sample changed count seed)))
      (format t "~&Quicklisp dists ~A and ~A: ~D projects changed, ~D drawn with seed ~D.~%"
              (first old) (first new) (length changed) (length chosen) seed)
      (finish-output)
      (dolist (release chosen)
        (let* ((before (find (first release) old-releases :key #'first :test #'string=))
               (old-files (relative-files (unpack before)))
               (new-files (relative-files (unpack release))))
          (maphash
           (lambda (path old-file)
             (let ((new-file (gethash path new-files)))
               (when new-file
                 (incf pairs)
                 (if (equalp (file-octets old-file) (file-octets new-file))
                     (incf same)
                     (handler-case
                         (handler-bind ((cl-structural-diff:diff-fallback
                                          (lambda (condition) (declare (ignore condition)) nil)))
                           (multiple-value-bind (old-tree old-text) (cl-structural-diff:read-source-file old-file)
                             (multiple-value-bind (new-tree new-text) (cl-structural-diff:read-source-file new-file)
                               (incf compared)
                               (let* ((clock (get-internal-real-time))
                                      (script (cl-structural-diff:diff-source old-tree new-tree))
                                      (seconds (/ (- (get-internal-real-time) clock)
                                                  internal-time-units-per-second))
                                      (problems '()))
                                 (push (list seconds (concatenate 'string (sixth release) "/" path)
                                             (length old-text) (length new-text))
                                       times)
                                 (dolist (edit (cl-structural-diff:script-edits script))
                                   (incf (gethash (cl-structural-diff:edit-kind edit) edits 0)))
                                 (unless (string= (cl-structural-diff:patch-source old-tree script) new-text)
                                   (push "the patch is not the newer text" problems))
                                 (when (notany (lambda (mark) (or (search mark old-text) (search mark new-text)))
                                               *marks*)
                                   (incf viewed)
                                   (let ((view (after-head (cl-structural-diff:render-source-diff
                                                           old-tree script :context nil :layout t))))
                                     (unless (and (string= (strip-view view :base) old-text)
                                                  (string= (strip-view view :target) new-text))
                                       (push "the inline view does not hold both texts" problems))))
                                 (multiple-value-bind (base target)
                                     (html-sides (cl-structural-diff:render-html
                                                  old-tree script :page nil :context nil :layout t))
                                   (incf html)
                                   (unless (and base (string= base old-text) (string= target new-text))
                                     (push "the HTML is not well formed or does not hold both texts"
                                           problems)))
                                 (cl-structural-diff:source-changes old-tree script :layout t)
                                 (cl-structural-diff:render-source-diff old-tree script :style :side-by-side)
                                 (if problems
                                     (push (list (concatenate 'string (sixth release) "/" path)
                                                 (format nil "~{~A~^; ~}" problems))
                                           failures)
                                     (incf passed))))))
                       (cl-structural-diff:source-encoding-error ()
                         (incf not-utf-8))
                       (error (condition)
                         (push (list (concatenate 'string (sixth release) "/" path)
                                     (princ-to-string condition))
                               failures)))))))
           old-files))))
    (setf times (sort times #'> :key #'first))
    (format t "~&Files in both: ~D~%Unchanged: ~D~%Not UTF-8: ~D~%Diffed: ~D~%Inline views taken apart: ~D~%HTML views taken apart: ~D~%Passed: ~D~%"
            pairs same not-utf-8 compared viewed html passed)
    (format t "~&Edits by kind:~{ ~(~A~) ~D~}~%"
            (let ((list '()))
              (maphash (lambda (kind n) (push n list) (push kind list)) edits)
              list))
    (when times
      (format t "~&Seconds per diff: total ~,2F, mean ~,4F, median ~,4F, longest ~,2F~%"
              (reduce #'+ times :key #'first)
              (/ (reduce #'+ times :key #'first) (length times))
              (first (nth (floor (length times) 2) times))
              (first (first times)))
      (format t "~&The slowest diffs (seconds, file, characters before and after):~%~:{  ~,2F ~A ~D ~D~%~}"
              (subseq times 0 (min 5 (length times)))))
    (format t "~&Failures: ~D~%~:{  ~A: ~A~%~}" (length failures) (reverse failures))
    (format t "~&Seconds: ~,1F~%" (/ (- (get-internal-real-time) start) internal-time-units-per-second))
    (finish-output)
    (sb-ext:exit :code (if failures 1 0))))

(main)

;;;; tests/tools/merge-replay.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Replays real merges with MERGE-SOURCE.
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/merge-replay.lisp [count [seed]]
;;;;
;;;; The histories are this checkout's and those of COUNT projects (20
;;;; unless given) of the latest Quicklisp dist that have a git repository
;;;; on gitlab.common-lisp.net under the project's own name, drawn with the
;;;; harness's generator seeded with SEED (7 unless given) and cloned into
;;;; .corpus/merge-replay/.  For every merge commit with two parents and
;;;; one merge base, every .lisp or .asd file that both parents changed
;;;; from the base, and that all four commits have, is merged again: by
;;;; MERGE-SOURCE, and by git merge-file, git's own merge of lines.  Each
;;;; result is held against the file as it was committed.
;;;;
;;;; The counts are reported, not promised: a committed merge can hold
;;;; changes of its own, so a clean merge that differs from it is not
;;;; always wrong.  Only an error inside MERGE-SOURCE fails the tool.
;;;; Nothing is loaded or evaluated from a repository.  It runs on SBCL
;;;; only, and needs git and the network.

(load (merge-pathnames "quicklisp.lisp" *load-truename*))

(in-package #:cl-structural-diff/corpus)

(defparameter *replay* (merge-pathnames ".corpus/merge-replay/" *root*)
  "Where the repositories are cloned.")

(defparameter *host* "https://gitlab.common-lisp.net/"
  "Where the projects' repositories are looked for.")

(defparameter *most-merges* 300
  "The most merge commits replayed in one repository, newest first.")

(defparameter *most-tries* 400
  "The most projects asked for a repository before the sample stops.")

(defun git (directory &rest arguments)
  "Two values: what git printed when run in DIRECTORY with ARGUMENTS, read
as ISO 8859-1, and its exit status."
  (let* ((output (make-string-output-stream))
         (process (sb-ext:run-program "git" arguments :search t :output output :error nil
                                                      :input nil
                                                      :directory (namestring directory)
                                                      :external-format :latin-1)))
    (values (get-output-stream-string output) (sb-ext:process-exit-code process))))

(defun git-octets (directory &rest arguments)
  "The octets git prints when run in DIRECTORY with ARGUMENTS, or NIL when
its status is not 0."
  (multiple-value-bind (text status) (apply #'git directory arguments)
    (and (zerop status) (map '(vector (unsigned-byte 8)) #'char-code text))))

(defun lines-of (text)
  (with-input-from-string (in text)
    (loop for line = (read-line in nil)
          while line
          unless (zerop (length line)) collect line)))

(defun repository-p (project)
  "True if the host has a git repository for PROJECT under its own name."
  (zerop (sb-ext:process-exit-code
          (sb-ext:run-program "timeout" (list "60" "git" "ls-remote" "--heads"
                                              (format nil "~A~A/~A.git" *host* project project))
                              :search t :output nil :error nil :input nil
                              :environment (cons "GIT_TERMINAL_PROMPT=0" (sb-ext:posix-environ))))))

(defun sample-projects (count seed)
  "Up to COUNT projects of the Quicklisp dist that have a repository on the
host, in the order the seeded draw finds them."
  (let ((found '()))
    (loop for release in (sample (releases) *most-tries* seed)
          for project = (first release)
          until (>= (length found) count)
          do (when (repository-p project)
               (push project found)))
    (nreverse found)))

(defun clone (project)
  "Clone PROJECT's repository, without a work tree, unless it is there, and
return its directory."
  (let ((directory (merge-pathnames (concatenate 'string project ".git/") *replay*)))
    (unless (probe-file directory)
      (ensure-directories-exist *replay*)
      (run "git" "clone" "-q" "--bare" (format nil "~A~A/~A.git" *host* project project)
           (namestring directory)))
    directory))

(defun write-octets (pathname octets)
  (with-open-file (out pathname :direction :output :element-type '(unsigned-byte 8)
                                :if-exists :supersede :if-does-not-exist :create)
    (write-sequence octets out)))

(defun line-merge-clean-p (directory base ours theirs)
  "Two values: whether git merge-file merges the octets BASE, OURS and
THEIRS without a conflict, and what it makes of them."
  (let ((files (loop for name in '("base" "ours" "theirs")
                     collect (merge-pathnames (concatenate 'string "replay-" name) *replay*))))
    (mapc #'write-octets files (list base ours theirs))
    (multiple-value-bind (text status)
        (apply #'git directory "merge-file" "-p" (mapcar #'namestring (list (second files) (first files) (third files))))
      (values (zerop status) text))))

(defun lisp-path-p (path)
  (let ((dot (position #\. path :from-end t)))
    (and dot (member (subseq path (1+ dot)) '("lisp" "asd") :test #'string=))))

(defun replay (name directory tally)
  "Replay the merges of the repository in DIRECTORY, adding to TALLY."
  (let ((merges (subseq (lines-of (git directory "rev-list" "--merges" "--parents" "HEAD")) 0)))
    (setf merges (subseq merges 0 (min *most-merges* (length merges))))
    (dolist (line merges)
      (let ((commits (words line)))
        (when (= (length commits) 3)
          (destructuring-bind (merge ours theirs) commits
            (let ((bases (lines-of (git directory "merge-base" "--all" ours theirs))))
              (when (= (length bases) 1)
                (let* ((base (first bases))
                       (changed (lambda (commit)
                                  (lines-of (git directory "diff" "--name-only" "--no-renames" base commit))))
                       (paths (remove-if-not #'lisp-path-p
                                             (intersection (funcall changed ours) (funcall changed theirs)
                                                           :test #'string=))))
                  (dolist (path paths)
                    (let ((octets (loop for commit in (list base ours theirs merge)
                                        collect (git-octets directory "cat-file" "-p"
                                                            (format nil "~A:~A" commit path)))))
                      (when (every #'identity octets)
                        (incf (getf (cdr tally) :files))
                        (let ((texts (mapcar (lambda (o)
                                               (handler-case (cl-structural-diff/source::decode-utf-8 o)
                                                 (error () nil)))
                                             octets)))
                          (if (notevery #'identity texts)
                              (incf (getf (cdr tally) :not-utf-8))
                              (destructuring-bind (base-text ours-text theirs-text committed) texts
                                (multiple-value-bind (line-clean line-text)
                                    (line-merge-clean-p directory (first octets) (second octets) (third octets))
                                  (let ((line-same (and line-clean
                                                        (equalp (map '(vector (unsigned-byte 8)) #'char-code line-text)
                                                                (fourth octets))))
                                        (start (get-internal-real-time)))
                                    (handler-case
                                        (multiple-value-bind (text conflicts count)
                                            (cl-structural-diff:merge-source base-text ours-text theirs-text)
                                          (declare (ignore conflicts))
                                          (let ((clean (zerop count))
                                                (same (string= text committed)))
                                            (incf (getf (cdr tally)
                                                        (cond ((and clean same) :same)
                                                              (clean :differs)
                                                              (t :conflict))))
                                            (incf (getf (cdr tally)
                                                        (cond ((and line-clean line-same) :line-same)
                                                              (line-clean :line-differs)
                                                              (t :line-conflict))))
                                            (when (and (not line-clean) clean same)
                                              (incf (getf (cdr tally) :better)))
                                            (when (and clean (not same))
                                              (format t "  ~A ~A ~A: the structural merge is clean and differs from the commit; git's merge of lines ~A.~%"
                                                      name (subseq merge 0 7) path
                                                      (cond ((not line-clean) "conflicts")
                                                            (line-same "gives the commit")
                                                            ((string= text line-text) "gives the same text")
                                                            (t "is clean and differs too"))))
                                            (when (and line-clean line-same (not (and clean same)))
                                              (incf (getf (cdr tally) :worse))
                                              (format t "  ~A ~A ~A: git's merge of lines gives the commit, the structural merge ~:[differs~;conflicts~].~%"
                                                      name (subseq merge 0 7) path (not clean)))))
                                      (error (condition)
                                        (incf (getf (cdr tally) :errors))
                                        (format t "  ~A ~A ~A: ~A~%" name (subseq merge 0 7) path condition)))
                                    (incf (getf (cdr tally) :seconds)
                                          (/ (- (get-internal-real-time) start)
                                             internal-time-units-per-second)))))))))))))))))
    tally))

(defun main ()
  (let* ((count (argument 0 20))
         (seed (argument 1 7))
         (projects (sample-projects count seed))
         (tallies '()))
    (format t "Projects with a repository on ~A: ~{~A~^, ~}.~%" *host* projects)
    (flet ((tally (name directory)
             (let ((tally (list name :files 0 :not-utf-8 0 :same 0 :differs 0 :conflict 0
                                :line-same 0 :line-differs 0 :line-conflict 0 :better 0 :worse 0
                                :errors 0 :seconds 0)))
               (handler-case (replay name directory tally)
                 (error (condition)
                   (format t "  ~A: skipped, ~A~%" name condition)))
               (push tally tallies))))
      (tally "cl-structural-diff" *root*)
      (dolist (project projects)
        (tally project (handler-case (clone project)
                         (error (condition)
                           (format t "  ~A: not cloned, ~A~%" project condition)
                           nil)))))
    (setf tallies (nreverse (remove-if (lambda (tally) (zerop (getf (cdr tally) :files))) tallies)))
    (format t "~%~22A ~5@A ~5@A | ~5@A ~7@A ~8@A | ~5@A ~7@A ~8@A | ~6@A ~5@A ~6@A~%"
            "repository" "files" "!utf8" "same" "differs" "conflict" "same" "differs" "conflict"
            "better" "worse" "errors")
    (format t "~22A ~11@A | ~22@A | ~22@A~%" "" "" "structural merge" "git merge-file")
    (let ((total (list "total")))
      (dolist (tally tallies)
        (loop for (key value) on (cdr tally) by #'cddr
              do (incf (getf (cdr total) key 0) value))
        (format t "~22A ~5D ~5D | ~5D ~7D ~8D | ~5D ~7D ~8D | ~6D ~5D ~6D~%"
                (first tally) (getf (cdr tally) :files) (getf (cdr tally) :not-utf-8)
                (getf (cdr tally) :same) (getf (cdr tally) :differs) (getf (cdr tally) :conflict)
                (getf (cdr tally) :line-same) (getf (cdr tally) :line-differs)
                (getf (cdr tally) :line-conflict)
                (getf (cdr tally) :better) (getf (cdr tally) :worse) (getf (cdr tally) :errors)))
      (format t "~22A ~5D ~5D | ~5D ~7D ~8D | ~5D ~7D ~8D | ~6D ~5D ~6D~%"
              "total" (getf (cdr total) :files 0) (getf (cdr total) :not-utf-8 0)
              (getf (cdr total) :same 0) (getf (cdr total) :differs 0) (getf (cdr total) :conflict 0)
              (getf (cdr total) :line-same 0) (getf (cdr total) :line-differs 0)
              (getf (cdr total) :line-conflict 0)
              (getf (cdr total) :better 0) (getf (cdr total) :worse 0) (getf (cdr total) :errors 0))
      (format t "~%better: git's merge of lines conflicts and the structural merge gives the commit.~%~
                 worse: git's merge of lines gives the commit and the structural merge doesn't.~%~
                 Structural merges took ~,1F s in all.~%"
              (getf (cdr total) :seconds 0))
      (sb-ext:exit :code (if (zerop (getf (cdr total) :errors 0)) 0 1)))))

(handler-case (main)
  (error (condition)
    (format t "Error: ~A~%" condition)
    (sb-ext:exit :code 1)))

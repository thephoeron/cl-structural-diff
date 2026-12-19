;;;; tests/tools/git-check.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The git command under real git, configured as docs/git.md says.
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/git-check.lisp
;;;;
;;;; It makes a repository in .scratch/git-check/, which git ignores, with
;;;; the attribute diff=lisp on *.lisp and bin/cl-structural-diff-git as
;;;; the command of that driver.  It commits files, changes them in every
;;;; way git tells an external diff about (an edit, an addition, a
;;;; deletion, a rename with an edit, a change of mode, a binary file, a
;;;; file that is not UTF-8, a change of white space alone, a conflict),
;;;; and checks what git diff, git show --ext-diff, git log -p --ext-diff
;;;; and git difftool print.  In a second repository, in
;;;; .scratch/git-check/merge-repository/, with the attribute merge=lisp
;;;; and the command with --merge as that driver, it merges branches that
;;;; change files in ways git's own merge of lines can't merge, and in
;;;; ways that conflict, and checks what the merge leaves.  Then it runs
;;;; git log -p --ext-diff over the history of this checkout, every .lisp
;;;; and .asd file through the command, and counts the paths, the
;;;; fallbacks and the failures.
;;;;
;;;; It runs on SBCL only and needs git; the environment variable GIT names
;;;; another git program, and CL_STRUCTURAL_DIFF_GIT_COMMAND another command
;;;; for git to call, such as the PowerShell launcher on Windows:
;;;;
;;;;   powershell -NoProfile -ExecutionPolicy Bypass -File C:/path/bin/cl-structural-diff-git.ps1
;;;;
;;;; The command is a line that git hands to its shell, so a Windows path in
;;;; it is written with forward slashes.  The history is as deep as the
;;;; checkout's: in CI it is fetched whole.  It exits with status 0 only when
;;;; every check passed.

(require "asdf")

(defpackage #:cl-structural-diff/git-check
  (:use #:cl))
(in-package #:cl-structural-diff/git-check)

(defparameter *root*
  (make-pathname :name nil :type nil :version nil
                 :directory (butlast (pathname-directory *load-truename*) 2)
                 :defaults *load-truename*)
  "The top of the checkout.")

(defparameter *command*
  (or (sb-ext:posix-getenv "CL_STRUCTURAL_DIFF_GIT_COMMAND")
      (sb-ext:native-namestring (merge-pathnames "bin/cl-structural-diff-git" *root*)))
  "The command git is to call.")

(defparameter *git* (or (sb-ext:posix-getenv "GIT") "git")
  "The git program.")

(defparameter *repository* (merge-pathnames ".scratch/git-check/repository/" *root*)
  "Where the repository is made.")

(defvar *failures* '()
  "The checks that failed, newest first.")

(defvar *checks* 0
  "How many checks were made.")

(defun check (description passed &optional detail)
  (incf *checks*)
  (format t "~:[FAIL~;ok  ~] ~A~%" passed description)
  (unless passed
    (when detail
      (format t "~A~%" detail))
    (push description *failures*))
  passed)

(defun git (directory &rest arguments)
  "Run git in DIRECTORY with ARGUMENTS.  Three values: what it printed, what
it printed on standard error, and its exit status."
  (let* ((output (make-string-output-stream))
         (errors (make-string-output-stream))
         (process (sb-ext:run-program *git* arguments :search t :directory (namestring directory)
                                                     :output output :error errors :input nil
                                                     ;; Git prints a file's octets as they are, and
                                                     ;; the files here are not all UTF-8.
                                                     :external-format :latin-1)))
    (values (get-output-stream-string output)
            (get-output-stream-string errors)
            (sb-ext:process-exit-code process))))

(defun git! (&rest arguments)
  "Run git in the repository and return what it printed.  A status other
than 0 is an error."
  (multiple-value-bind (output errors status) (apply #'git *repository* arguments)
    (unless (zerop status)
      (error "git ~{~A~^ ~} exited with status ~D: ~A" arguments status errors))
    output))

(defun octets (&rest parts)
  "The octets of PARTS, strings of characters below 128 and integers."
  (let ((octets '()))
    (dolist (part parts)
      (if (integerp part)
          (push part octets)
          (loop for char across part do (push (char-code char) octets))))
    (coerce (nreverse octets) '(vector (unsigned-byte 8)))))

(defun put (name &rest parts)
  "Write the file NAME in the repository, of the octets of PARTS."
  (let ((pathname (merge-pathnames name *repository*)))
    (ensure-directories-exist pathname)
    (with-open-file (out pathname :direction :output :element-type '(unsigned-byte 8)
                                  :if-exists :supersede :if-does-not-exist :create)
      (write-sequence (apply #'octets parts) out))))

(defun lines (&rest lines)
  (format nil "~{~A~%~}" lines))

(defun section (output path)
  "The part of OUTPUT, git's diff, about PATH: from its diff --git line to
the next one."
  (let* ((start (search (format nil "diff --git a/~A " path) output))
         (end (and start (search (format nil "~%diff --git ") output :start2 (1+ start)))))
    (and start (subseq output start (if end (1+ end) (length output))))))

(defun has (output &rest pieces)
  "True if OUTPUT holds each of PIECES, in order."
  (let ((place 0))
    (dolist (piece pieces t)
      (let ((found (search piece output :start2 place)))
        (unless found
          (return nil))
        (setf place (+ found (length piece)))))))

(defun check-has (description output &rest pieces)
  (check description (and output (apply #'has output pieces))
         (format nil "  wanted, in order: ~S~%  got: ~S" pieces output)))

;;; The repository.

(defun make-repository ()
  (let ((old (merge-pathnames ".scratch/git-check/" *root*)))
    (when (probe-file old)
      (sb-ext:delete-directory old :recursive t)))
  (ensure-directories-exist *repository*)
  (git! "init" "-q" "-b" "main")
  (git! "config" "user.name" "git-check")
  (git! "config" "user.email" "git-check@example.invalid")
  (git! "config" "commit.gpgsign" "false")
  ;; Windows: files as they are written, whatever git is set to elsewhere.
  (git! "config" "core.autocrlf" "false")
  (git! "config" "diff.lisp.command" *command*)
  (put ".gitattributes" (lines "*.lisp diff=lisp"))
  (put "edit.lisp" (lines "(defun f (x)" "  ;; Add one." "  (+ x 1))" "" "(defun g () 2)"))
  (put "gone.lisp" (lines "(defun gone () nil)"))
  (put "old-name.lisp" (lines "(defun named (a b)" "  (list a b))" "" "(defun other () 3)" ""
                              "(defun third-form () 4)"))
  (put "mode.lisp" (lines "(defun mode () 1)"))
  (put "binary.lisp" "(a)" 0 "(b)" 10)
  (put "latin.lisp" (lines "(a)") "(caf" #xE9 ")" 10)
  (put "spaces.lisp" (lines "(defun s (x)" "  (* x x))"))
  (put "plain.txt" (lines "one" "two"))
  (git! "add" "-A")
  (git! "commit" "-q" "-m" "First")
  ;; Every kind of change.
  (put "edit.lisp" (lines "(defun g () 2)" "" "(defun f (x)" "  ;; Add one." "  (+ x 2))"))
  (git! "rm" "-q" "gone.lisp")
  (git! "mv" "old-name.lisp" "new-name.lisp")
  (put "new-name.lisp" (lines "(defun named (a b)" "  (list b a))" "" "(defun other () 3)" ""
                              "(defun third-form () 4)"))
  #-win32
  (sb-ext:run-program "chmod" (list "+x" (namestring (merge-pathnames "mode.lisp" *repository*))) :search t)
  (put "added.lisp" (lines "(defun added () t)"))
  (put "binary.lisp" "(a)" 0 "(c)" 10)
  (put "latin.lisp" (lines "(b)") "(caf" #xE9 ")" 10)
  (put "spaces.lisp" (lines "(defun s (x)" "    (* x x))"))
  (put "plain.txt" (lines "one" "three"))
  (git! "add" "-A")
  ;; Windows has no mode bits for git to see in the work tree; the index
  ;; takes the change directly.  Elsewhere this changes nothing.
  (git! "update-index" "--chmod=+x" "mode.lisp"))

(defun check-kinds (output where)
  "Check what git printed, OUTPUT, for the changes MAKE-REPOSITORY staged."
  (flet ((check-path (what path &rest pieces)
           (apply #'check-has (format nil "~A: ~A" where what) (section output path) pieces)))
    (check-path "an edit is a structural diff, with moves" "edit.lisp"
                (lines "diff --git a/edit.lisp b/edit.lisp") "--- a/edit.lisp" "+++ b/edit.lisp"
                "{>1 (defun g () 2)>}" "(+ x [-1-]{+2+}))" "[<1 (defun g () 2)<]")
    (check-path "a deletion" "gone.lisp"
                (lines "deleted file mode 100644") "+++ /dev/null" "[-(defun gone () nil)-]")
    (check-path "a rename with an edit: git's header and the new path" "old-name.lisp"
                (lines "diff --git a/old-name.lisp b/new-name.lisp") "rename from old-name.lisp"
                "rename to new-name.lisp" "--- a/old-name.lisp" "+++ b/new-name.lisp" "(list {+b+} a [-b-]))")
    (check-path "a change of mode" "mode.lisp" (lines "old mode 100644" "new mode 100755"))
    (check (format nil "~A: a change of mode alone has no file names" where)
           (not (search "---" (or (section output "mode.lisp") "---"))))
    (check-path "an addition" "added.lisp"
                (lines "new file mode 100644") "--- /dev/null" "+++ b/added.lisp" "{+(defun added () t)+}")
    (check-path "a binary file" "binary.lisp" "Binary files a/binary.lisp and b/binary.lisp differ")
    (check-path "a file that is not UTF-8" "latin.lisp" "Not UTF-8, so this compares lines." "-(a)" "+(b)")
    (check-path "white space alone" "spaces.lisp" "Only white space changed.")
    (check-path "a file without the attribute gets git's own diff" "plain.txt" "-two" "+three")))

(defun check-small-repository ()
  (make-repository)
  ;; git diff uses the driver without being asked; git show and git log
  ;; need --ext-diff.
  (multiple-value-bind (output errors status) (git *repository* "diff" "--cached" "-M")
    (check "git diff --cached exits with status 0" (zerop status) errors)
    (check-kinds output "git diff --cached"))
  (git! "commit" "-q" "-m" "Second")
  (let ((output (git! "show" "--ext-diff" "-M" "--format=" "HEAD")))
    (check-kinds output "git show --ext-diff"))
  (check "git show without --ext-diff uses git's own diff"
         (has (git! "show" "-M" "--format=" "HEAD") "-  (+ x 1))" "+  (+ x 2))"))
  (check-has "git log -p --ext-diff shows both commits through the command"
             (git! "log" "-p" "--ext-diff" "--format=== %s") "== Second" "{+2+}" "== First"
             "--- /dev/null" "{+(defun gone () nil)+}")
  (check-has "options in the driver's command reach it"
             (git! "-c" (format nil "diff.lisp.command=~A --side-by-side --width 80" *command*)
                   "show" "--ext-diff" "--format=" "HEAD" "--" "edit.lisp")
             "(+ x [-1-]))" " | " "(+ x {+2+}))")
  ;; A change in the work tree: git passes the file itself as the new side.
  (put "edit.lisp" (lines "(defun g () 3)" "" "(defun f (x)" "  ;; Add one." "  (+ x 2))"))
  (check-has "git diff in the work tree" (git! "diff") "(defun g () [-2-]{+3+})")
  (git! "checkout" "-q" "--" "edit.lisp")
  ;; git difftool's command, given the two files.  Where the path has the
  ;; attribute, git difftool goes through the driver instead (seen with git
  ;; 2.43), so the attribute is taken away for this check.
  (progn
    (delete-file (merge-pathnames ".gitattributes" *repository*))
    (unwind-protect
         (let ((output (git! "difftool" "-y" "-x" *command* "HEAD~1" "HEAD" "--" "edit.lisp")))
           (check-has "git difftool with the command as its tool: two files, no header of git's"
                      output "--- " "+++ " "(+ x [-1-]{+2+}))")
           (check "git difftool's form has no header of git's" (not (search "diff --git" output))))
      (put ".gitattributes" (lines "*.lisp diff=lisp"))))
  (git! "config" "difftool.lisp.cmd" (format nil "~A \"$LOCAL\" \"$REMOTE\"" *command*))
  (check-has "git difftool with the command configured as a tool, where the driver takes precedence"
             (git! "difftool" "-y" "-t" "lisp" "HEAD~1" "HEAD" "--" "edit.lisp")
             "diff --git a/edit.lisp b/edit.lisp" "(+ x [-1-]{+2+}))")
  ;; A conflict: the unmerged path, one word.
  (git! "checkout" "-q" "-b" "side" "HEAD~1")
  (put "edit.lisp" (lines "(defun f (x)" "  ;; Add one." "  (+ x 10))" "" "(defun g () 2)"))
  (git! "commit" "-q" "-am" "Side")
  (git! "checkout" "-q" "main")
  (multiple-value-bind (output errors status) (git *repository* "merge" "-q" "side")
    (declare (ignore output errors))
    (check "the merge conflicts" (not (zerop status))))
  ;; The manual says git calls the command with one word for an unmerged
  ;; path.  git 2.43 was seen to write this line itself instead, in git diff
  ;; --cached; either way it is the line.
  (check-has "an unmerged path" (git! "diff" "--cached" "--" "edit.lisp") "* Unmerged path edit.lisp")
  (git! "merge" "--abort"))

;;; The merge driver.

(defparameter *merge-repository* (merge-pathnames ".scratch/git-check/merge-repository/" *root*)
  "Where the repository for the merge driver is made.")

(defun mgit (&rest arguments)
  "Run git in the merge driver's repository.  Three values, as GIT."
  (apply #'git *merge-repository* arguments))

(defun mgit! (&rest arguments)
  (multiple-value-bind (output errors status) (apply #'mgit arguments)
    (unless (zerop status)
      (error "git ~{~A~^ ~} exited with status ~D: ~A" arguments status errors))
    output))

(defun mput (name &rest parts)
  (let ((*repository* *merge-repository*))
    (apply #'put name parts)))

(defun file-text (name)
  "The text of the file NAME in the merge driver's repository, each octet a
character."
  (with-open-file (in (merge-pathnames name *merge-repository*) :element-type '(unsigned-byte 8))
    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence octets in)
      (map 'string #'code-char octets))))

(defun merge-branches (name base ours theirs)
  "Commit BASE as the file NAME on a new branch, OURS on top of it as the
branch ours and THEIRS as the branch theirs, check ours out and merge
theirs into it.  Each side is a list of the parts of the file, or NIL for
a file that isn't there.  Two values: git merge's status and the file as
the merge left it."
  (mgit! "checkout" "-q" "--orphan" (format nil "base-~A" name))
  (mgit "rm" "-q" "-rf" "--cached" ".")
  (mput ".gitattributes" (lines "*.lisp merge=lisp" "big.lisp merge=lisp conflict-marker-size=10"
                                "*.dat merge=lisp"))
  (apply #'mput name base)
  (mgit! "add" ".gitattributes" name)
  (mgit! "commit" "-q" "-m" "Base")
  (mgit! "checkout" "-q" "-b" (format nil "theirs-~A" name))
  (apply #'mput name theirs)
  (mgit! "commit" "-q" "-am" "Theirs")
  (mgit! "checkout" "-q" "-b" (format nil "ours-~A" name) (format nil "base-~A" name))
  (apply #'mput name ours)
  (mgit! "commit" "-q" "-am" "Ours")
  (multiple-value-bind (output errors status) (mgit "merge" "-q" "--no-edit" (format nil "theirs-~A" name))
    (declare (ignore output errors))
    (let ((text (file-text name)))
      (when (/= status 0)
        (mgit "merge" "--abort"))
      (values status text))))

(defun git-version ()
  "The version of git, as a list of its numbers."
  (let ((words (git *root* "--version")))
    ;; "git version 2.43.0", and on some systems more words after it.
    (with-input-from-string (in (subseq words (length "git version ")))
      (loop for number = (parse-integer (with-output-to-string (out)
                                          (loop for char = (read-char in nil)
                                                while (and char (digit-char-p char))
                                                do (write-char char out)))
                                        :junk-allowed t)
            while number
            collect number))))

(defun check-merge-driver ()
  (let ((old *merge-repository*))
    (when (probe-file old)
      (sb-ext:delete-directory old :recursive t)))
  (ensure-directories-exist *merge-repository*)
  (mgit! "init" "-q" "-b" "main")
  (mgit! "config" "user.name" "git-check")
  (mgit! "config" "user.email" "git-check@example.invalid")
  (mgit! "config" "core.autocrlf" "false")
  (mgit! "config" "merge.lisp.name" "cl-structural-diff")
  (mgit! "config" "merge.lisp.driver" (format nil "~A --merge %O %A %B %L %P %S %X %Y" *command*))
  (multiple-value-bind (status text)
      (merge-branches "one-line.lisp" (list (lines "(defun f (x) (+ x 1))"))
                      (list (lines "(defun f (y) (+ x 1))")) (list (lines "(defun f (x) (+ x 2))")))
    (check "two edits on one line of one form merge" (zerop status))
    (check "and the file holds both" (string= text (lines "(defun f (y) (+ x 2))")) text))
  (multiple-value-bind (status text)
      (merge-branches "moved.lisp" (list (lines "(defun f () 1)" "" "(defun g () 2)"))
                      (list (lines "(defun g () 2)" "" "(defun f () 1)"))
                      (list (lines "(defun f () 10)" "" "(defun g () 2)")))
    (check "a moved form and an edit of it merge" (zerop status))
    (check "and the edit is where the form moved" (string= text (lines "(defun g () 2)" "" "(defun f () 10)"))
           text))
  (multiple-value-bind (status text)
      (merge-branches "conflict.lisp" (list (lines "(f 1)")) (list (lines "(f 2)")) (list (lines "(f 3)")))
    (check "two edits of one number conflict" (= status 1))
    (check-has "and the conflict is written with markers" text "<<<<<<< " "(f 2)" "=======" "(f 3)" ">>>>>>> ")
    (check "and no label is a placeholder git didn't fill" (not (search "%X" text)) text)
    ;; git 2.44 and later fill %Y with the branch merged; git before 2.44
    ;; leaves it, and the driver writes theirs.
    (let ((version (git-version)))
      (check (format nil "and git ~{~A~^.~} names the other side ~:[theirs~;by its branch~]"
                     version (or (> (first version) 2) (and (= (first version) 2) (>= (second version) 44))))
             (search (if (or (> (first version) 2) (and (= (first version) 2) (>= (second version) 44)))
                         ">>>>>>> theirs-conflict.lisp"
                         (format nil ">>>>>>> theirs~%"))
                     text)
             text)))
  (multiple-value-bind (status text)
      (merge-branches "big.lisp" (list (lines "(f 1)")) (list (lines "(f 2)")) (list (lines "(f 3)")))
    (declare (ignore status))
    (check-has "the attribute conflict-marker-size reaches the driver" text "<<<<<<<<<< " ">>>>>>>>>> "))
  (mgit! "config" "merge.lisp.driver" (format nil "~A --merge --diff3 %O %A %B %L %P %S %X %Y" *command*))
  (multiple-value-bind (status text)
      (merge-branches "diff3.lisp" (list (lines "(f 1)")) (list (lines "(f 2)")) (list (lines "(f 3)")))
    (declare (ignore status))
    (check-has "--diff3 in the driver shows the base too" text "<<<<<<< " "(f 2)" "||||||| " "(f 1)" "======="))
  (mgit! "config" "merge.lisp.driver" (format nil "~A --merge %O %A %B %L %P %S %X %Y" *command*))
  (multiple-value-bind (status text)
      (merge-branches "binary.dat" (list "a" 0 "b") (list "a" 0 "c") (list "x" 0 "b"))
    (check "a binary file conflicts" (not (zerop status)))
    (check "and ours is kept" (string= text (map 'string #'code-char (octets "a" 0 "c"))) text))
  (multiple-value-bind (status text)
      (merge-branches "latin.lisp" (list "(a)" 10 "(b)" 10 "(c)" 10)
                      (list "(a " 233 ")" 10 "(b)" 10 "(c)" 10) (list "(a)" 10 "(b)" 10 "(c " 233 ")" 10))
    (check "a file that is not UTF-8 merges by lines" (zerop status))
    (check "octet for octet" (string= text (map 'string #'code-char (octets "(a " 233 ")" 10 "(b)" 10 "(c " 233 ")" 10)))
           text)))

;;; The history of this checkout.

(defun check-history ()
  (let ((attributes (merge-pathnames ".scratch/git-check/attributes" *root*)))
    (with-open-file (out attributes :direction :output :if-exists :supersede)
      (format out "*.lisp diff=lisp~%*.asd diff=lisp~%"))
    (let ((start (get-internal-real-time)))
      (multiple-value-bind (output errors status)
          (git *root* "-c" (format nil "diff.lisp.command=~A" *command*)
               "-c" (format nil "core.attributesFile=~A" (sb-ext:native-namestring attributes))
               "log" "-p" "--ext-diff" "-M" "--format=commit %h")
        (let* ((seconds (/ (- (get-internal-real-time) start) internal-time-units-per-second))
               (commits (count-of output (format nil "~%commit ") (if (eql 0 (search "commit " output)) 1 0)))
               (paths (count-of output "diff --git a/" 0))
               (lisp (+ (count-of output (format nil ".lisp~%+++ ") 0)
                        (count-of output (format nil ".asd~%+++ ") 0)))
               (not-utf-8 (count-of output (format nil "~%Not UTF-8, so this compares lines.~%") 0))
               (failed (count-of output (format nil "~%The structural diff failed (") 0))
               (binary (count-of output (format nil "~%Binary files ") 0))
               (white (count-of output (format nil "~%Only white space changed.~%") 0)))
          (format t "History: ~D commits, ~D paths, ~D .lisp and .asd files with contents through the command,~%~
                     ~D not UTF-8, ~D whose structural diff failed, ~D binary, ~D with white space alone changed,~%~
                     in ~,1F s.~%"
                  commits paths lisp not-utf-8 failed binary white seconds)
          (check "git log -p --ext-diff over this checkout's history exits with status 0" (zerop status) errors)
          (check "no Lisp stopped before its diff was made" (not (search "stopped before it finished" errors)) errors)
          (check "no structural diff failed" (zerop failed))
          (check "the history has .lisp files with contents to compare" (plusp lisp)))))))

(defun count-of (text piece start)
  "How many times PIECE is in TEXT, plus START."
  (loop with count = start
        for place = (search piece text) then (search piece text :start2 (1+ place))
        while place
        do (incf count)
        finally (return count)))

(handler-case
    (progn
      (check-small-repository)
      (check-merge-driver)
      (check-history)
      (format t "~D checks: ~D passed, ~D failed.~%"
              *checks* (- *checks* (length *failures*)) (length *failures*))
      (sb-ext:exit :code (if *failures* 1 0)))
  (error (condition)
    (format t "Error: ~A~%" condition)
    (sb-ext:exit :code 1)))

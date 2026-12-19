;;;; tests/git.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of GIT-DIFF, the command git calls as an
;;;; external diff, with the words git passes for each kind of change and
;;;; git difftool's two, on files written for the purpose under .scratch/
;;;; in the checkout.  The tool tests/tools/git-check.lisp runs the command
;;;; under real git.

(in-package #:cl-structural-diff/tests)

;;; Files.

(defun scratch-file (name)
  "The pathname of the file NAME in the checkout's scratch directory, which
git ignores, made if it isn't there."
  (ensure-directories-exist (checkout-file (concatenate '(vector character) ".scratch/git/" name))))

(defun utf-8-octets (string)
  "The octets of STRING in UTF-8, a pair of UTF-16 surrogates taken as one
code point, as the library decodes it."
  (let ((octets '()))
    (loop with index = 0
          while (< index (length string))
          do (let ((code (char-code (char string index))))
               (incf index)
               (when (and (<= #xD800 code #xDBFF) (< index (length string))
                          (<= #xDC00 (char-code (char string index)) #xDFFF))
                 (setf code (+ #x10000 (ash (- code #xD800) 10) (- (char-code (char string index)) #xDC00)))
                 (incf index))
               (cond ((< code #x80) (push code octets))
                     ((< code #x800)
                      (push (logior #xC0 (ash code -6)) octets)
                      (push (logior #x80 (logand code #x3F)) octets))
                     ((< code #x10000)
                      (push (logior #xE0 (ash code -12)) octets)
                      (push (logior #x80 (logand (ash code -6) #x3F)) octets)
                      (push (logior #x80 (logand code #x3F)) octets))
                     (t
                      (push (logior #xF0 (ash code -18)) octets)
                      (push (logior #x80 (logand (ash code -12) #x3F)) octets)
                      (push (logior #x80 (logand (ash code -6) #x3F)) octets)
                      (push (logior #x80 (logand code #x3F)) octets)))))
    (coerce (nreverse octets) '(vector (unsigned-byte 8)))))

(defun put-file (name contents)
  "Write CONTENTS, a string, in UTF-8, or a sequence of octets, to the
scratch file NAME, and return its name as GIT-DIFF takes
it."
  (let ((pathname (scratch-file name)))
    (with-open-file (out pathname :direction :output :element-type '(unsigned-byte 8)
                                  :if-exists :supersede :if-does-not-exist :create)
      (write-sequence (if (stringp contents) (utf-8-octets contents) contents) out))
    (namestring pathname)))

(defun run-git-diff (&rest words)
  "Three values: what GIT-DIFF prints for WORDS, what it reports as a
problem, and its status."
  (let* ((out (make-string-output-stream :element-type 'character))
         (err (make-string-output-stream :element-type 'character))
         (status (git-diff words :stream out :error-stream err)))
    (values (get-output-stream-string out) (get-output-stream-string err) status)))

(defun fallback-reasons (&rest words)
  "The reasons of the DIFF-FALLBACK signals GIT-DIFF makes for WORDS."
  (let ((reasons '()))
    (handler-bind ((diff-fallback (lambda (condition)
                                    (push (diff-fallback-reason condition) reasons))))
      (let ((*standard-output* (make-broadcast-stream)))
        (git-diff words :stream (make-broadcast-stream) :error-stream (make-broadcast-stream))))
    (nreverse reasons)))

(defun lines (&rest lines)
  "LINES, each with a line feed after it, in one string."
  (format nil "~{~A~%~}" lines))

(defun starts-with-p (prefix string)
  (eql (search prefix string) 0))

(defun after-line (string line)
  "What STRING holds after the line LINE, or NIL."
  (let ((place (search (lines line) string)))
    (and place (subseq string (+ place (length line) 1)))))

(defparameter *git-old* (lines "(defun f (x)" "  ;; Add one." "  (+ x 1))"))
(defparameter *git-new* (lines "(defun f (x)" "  ;; Add one." "  (+ x 2))"))
(defparameter *git-shown* (lines "Compared as Common Lisp at level 1 (layout): 1 replacement." "@@ -1,3 +1,3 @@" "(defun f (x)" "  ;; Add one." "  (+ x [-1-]{+2+}))"))

(defun many-lines (prefix count)
  (with-output-to-string (out nil :element-type 'character)
    (dotimes (i count)
      (format out "~A~D~%" prefix i))))

;;; The words git passes.

(define-group git-command
  (check "git difftool's two words: the file names and the source diff"
         (let ((old (put-file "old.lisp" *git-old*))
               (new (put-file "new.lisp" *git-new*)))
           (multiple-value-bind (out err status) (run-git-diff old new)
             (all-true (string= out (concatenate '(vector character) (lines (format nil "--- ~A" old)
                                                                (format nil "+++ ~A" new))
                                                 *git-shown*))
                       (string= err "")
                       (eql status 0)))))
  (check "git's seven words: the header of a changed path, as git writes it"
         (multiple-value-bind (out err status)
             (run-git-diff "src/f.lisp" (put-file "old.lisp" *git-old*) "0123456789abcdef" "100644"
                           (put-file "new.lisp" *git-new*) "fedcba9876543210" "100644")
           (all-true (string= out (concatenate '(vector character)
                                               (lines "diff --git a/src/f.lisp b/src/f.lisp"
                                                      "index 0123456..fedcba9 100644"
                                                      "--- a/src/f.lisp"
                                                      "+++ b/src/f.lisp")
                                               *git-shown*))
                     (string= err "")
                     (eql status 0))))
  (check "an added path: its mode, and /dev/null for the old side"
         (string= (run-git-diff "f.lisp" "/dev/null" "." "." (put-file "new.lisp" "(a)") "abcdef0123" "100644")
                  (lines "diff --git a/f.lisp b/f.lisp" "new file mode 100644" "index 0000000..abcdef0"
                         "--- /dev/null" "+++ b/f.lisp" "Compared as Common Lisp at level 1 (layout): 1 insertion." "@@ -0,0 +1,1 @@" "{+(a)+}")))
  (check "a deleted path: its mode, and /dev/null for the new side"
         (string= (run-git-diff "f.lisp" (put-file "old.lisp" "(a)") "abcdef0123" "100755" "/dev/null" "." ".")
                  (lines "diff --git a/f.lisp b/f.lisp" "deleted file mode 100755" "index abcdef0..0000000"
                         "--- a/f.lisp" "+++ /dev/null" "Compared as Common Lisp at level 1 (layout): 1 deletion." "@@ -1,1 +0,0 @@" "[-(a)-]")))
  (check "a change of mode alone: both modes and nothing else"
         (let ((file (put-file "old.lisp" *git-old*)))
           (string= (run-git-diff "f.lisp" file "abcdef0123" "100644" file "abcdef0123" "100755")
                    (lines "diff --git a/f.lisp b/f.lisp" "old mode 100644" "new mode 100755"))))
  (check "a change of contents and mode: both modes, and the index line without a mode"
         (starts-with-p (lines "diff --git a/f.lisp b/f.lisp" "old mode 100644" "new mode 100755"
                               "index 1111111..2222222" "--- a/f.lisp")
                        (run-git-diff "f.lisp" (put-file "old.lisp" *git-old*) "1111111" "100644"
                                      (put-file "new.lisp" *git-new*) "2222222" "100755")))
  (check "the same contents and mode: the first line alone"
         (let ((file (put-file "old.lisp" *git-old*)))
           (string= (run-git-diff "f.lisp" file "1111111" "100644" file "1111111" "100644")
                    (lines "diff --git a/f.lisp b/f.lisp"))))
  (check "git's nine words, for a rename: the new path, and git's own header lines as given"
         (let ((header (lines "similarity index 90%" "rename from a.lisp" "rename to b.lisp"
                              "index 1111111..2222222 100644")))
           (string= (run-git-diff "a.lisp" (put-file "old.lisp" *git-old*) "1111111" "100644"
                                  (put-file "new.lisp" *git-new*) "2222222" "100644" "b.lisp" header)
                    (concatenate '(vector character) (lines "diff --git a/a.lisp b/b.lisp") header
                                 (lines "--- a/a.lisp" "+++ b/b.lisp") *git-shown*))))
  (check "git's header lines get a line feed when they end without one"
         (let ((file (put-file "old.lisp" *git-old*)))
           (all-true
            (string= (run-git-diff "a.lisp" file "1" "100644" file "1" "100644" "b.lisp" "rename from a.lisp")
                     (lines "diff --git a/a.lisp b/b.lisp" "rename from a.lisp"))
            (string= (run-git-diff "a.lisp" file "1" "100644" file "1" "100644" "b.lisp" "")
                     (lines "diff --git a/a.lisp b/b.lisp" "")))))
  (check "an unmerged path, one word: the line git writes for it"
         (multiple-value-bind (out err status) (run-git-diff "src/f.lisp")
           (all-true (string= out (lines "* Unmerged path src/f.lisp"))
                     (string= err "")
                     (eql status 0))))
  (check "/dev/null names a side that does not exist in git difftool's form too"
         (string= (run-git-diff "/dev/null" (put-file "new.lisp" "(a)"))
                  (lines "--- /dev/null" (format nil "+++ ~A" (namestring (scratch-file "new.lisp")))
                         "Compared as Common Lisp at level 1 (layout): 1 insertion." "@@ -0,0 +1,1 @@" "{+(a)+}")))
  (check "on Windows git names that side nul, in any case, and elsewhere nul is a file"
         (let ((windows (intersection '(:win32 :windows :mswindows) *features*))
               (seen '()))
           (git-diff (list "f.lisp" "NUL" "." "." "n" "abcdef0123" "100644")
                     :stream (make-broadcast-stream) :error-stream (make-broadcast-stream)
                     :path-parser (lambda (name)
                                    (push name seen)
                                    (scratch-file (if (string-equal name "nul") "old.lisp" "new.lisp"))))
           (if windows
               (equal seen '("n"))
               (equal (reverse seen) '("NUL" "n")))))
  (check "nul names a missing side only on Windows"
         (equal (list (let ((*features* (remove-if (lambda (f) (member f '(:win32 :windows :mswindows))) *features*)))
                        (cl-structural-diff/git::dev-null-p "nul"))
                      (let ((*features* (cons :win32 *features*)))
                        (list (cl-structural-diff/git::dev-null-p "NUL")
                              (cl-structural-diff/git::dev-null-p "null")
                              (cl-structural-diff/git::dev-null-p "/dev/null"))))
                '(nil (t nil t))))
  (check "the file names go through the path parser"
         (let ((seen '()))
           (git-diff (list "o" "n")
                     :stream (make-broadcast-stream)
                     :path-parser (lambda (name)
                                    (push name seen)
                                    (scratch-file (if (string= name "o") "old.lisp" "new.lisp"))))
           (equal (reverse seen) '("o" "n"))))
  (check "it writes to *standard-output* when no stream is given"
         (starts-with-p "Usage: " (with-output-to-string (*standard-output* nil :element-type 'character) (git-diff (list "--help")))))
  (check "a file of non-ASCII UTF-8 is diffed as source"
         (let ((old (put-file "old.lisp" "(a)"))
               (new (put-file "new.lisp" #(40 99 97 102 #xC3 #xA9 41))))
           (string= (after-line (run-git-diff old new) (format nil "+++ ~A" new))
                    (lines "Compared as Common Lisp at level 1 (layout): 1 replacement." "@@ -1,1 +1,1 @@" (format nil "([-a-]{+caf~C+})" (code-char #xE9)))))))

;;; Fallbacks.

(define-group git-fallbacks
  (check "a binary file: git's line, and a fallback for the reason :binary"
         (let ((old (put-file "old.lisp" *git-old*))
               (binary (put-file "binary.dat" #(1 2 0 3))))
           (all-true (string= (run-git-diff "f" old "1111111" "100644" binary "2222222" "100644")
                              (lines "diff --git a/f b/f" "index 1111111..2222222 100644"
                                     "Binary files a/f and b/f differ"))
                     (string= (run-git-diff binary old)
                              (lines (format nil "Binary files ~A and ~A differ" binary old)))
                     (equal (fallback-reasons binary old) '(:binary)))))
  (check "only a NUL in the first 8000 octets makes a file binary"
         (let ((late (make-array 8001 :element-type '(unsigned-byte 8) :initial-element 32))
               (early (make-array 8001 :element-type '(unsigned-byte 8) :initial-element 32))
               (old (put-file "old.lisp" "(a)")))
           (setf (aref late 8000) 0
                 (aref early 7999) 0)
           (equal (list (fallback-reasons old (put-file "late.dat" late))
                        (fallback-reasons old (put-file "early.dat" early)))
                  '(() (:binary)))))
  (check "a file that is not UTF-8: a note, a diff of lines, each octet one character"
         (let ((old (put-file "old.lisp" (lines "(a)" "(b)")))
               (new (put-file "latin-1.lisp" #(40 99 97 102 #xE9 41 10 40 98 41 10))))
           (all-true (string= (after-line (run-git-diff old new) (format nil "+++ ~A" new))
                              (lines "Not UTF-8, so this compares lines."
                                     "@@ -1,2 +1,2 @@" "-(a)" (format nil "+(caf~C)" (code-char #xE9)) " (b)"))
                     (equal (fallback-reasons old new) '(:not-utf-8))
                     (equal (fallback-reasons new old) '(:not-utf-8)))))
  (check "a structural diff that fails: a note naming the error, and a diff of lines"
         (let ((old (put-file "old.lisp" *git-old*))
               (new (put-file "new.lisp" *git-new*)))
           (let ((*structural-view* (lambda (old new options)
                                      (declare (ignore old new options))
                                      (error 'structural-diff-type-error :datum 1 :expected-type 'string))))
             (all-true (string= (after-line (run-git-diff old new) (format nil "+++ ~A" new))
                                (lines "The structural diff failed (structural-diff-type-error), so this compares lines."
                                       "@@ -1,3 +1,3 @@" " (defun f (x)" "   ;; Add one." "-  (+ x 1))" "+  (+ x 2))"))
                       (equal (fallback-reasons old new) '(:error))))))
  (check "a change of white space alone: one line that says so, unless --layout"
         (let ((old (put-file "old.lisp" *git-old*))
               (new (put-file "spaced.lisp" (lines "(defun f (x)" "  ;; Add one." "    (+ x 1))"))))
           (all-true (string= (after-line (run-git-diff old new) (format nil "+++ ~A" new))
                              (lines "Only white space changed."))
                     (multiple-value-bind (script base)
                         (diff-source *git-old* (lines "(defun f (x)" "  ;; Add one." "    (+ x 1))"))
                       (string= (after-line (run-git-diff "--layout" old new) (format nil "+++ ~A" new))
                                (render-source-diff base script :layout t)))
                     (search "[-" (run-git-diff "--layout" old new))))))

;;; The diff of lines.

(defun line-diff-of (old new &rest options)
  "What GIT-DIFF shows after the file names for the texts OLD and NEW, the
structural diff made to fail, so that it compares lines."
  (let ((old-file (put-file "old.txt" old))
        (new-file (put-file "new.txt" new))
        (*structural-view* (lambda (&rest arguments)
                             (declare (ignore arguments))
                             (error "No structural diff."))))
    (let ((shown (after-line (apply #'run-git-diff (append options (list old-file new-file)))
                             (format nil "+++ ~A" new-file))))
      (subseq shown (1+ (position #\Linefeed shown))))))

(define-group git-line-diff
  (check "lines in common are kept, the others deleted and inserted"
         (string= (line-diff-of (lines "a" "b" "c") (lines "a" "x" "c" "d"))
                  (lines "@@ -1,3 +1,4 @@" " a" "-b" "+x" " c" "+d")))
  (check "changes further apart than twice the context are in hunks of their own"
         (string= (line-diff-of (many-lines "a" 20) (concatenate '(vector character) "x" (many-lines "a" 20) "y"))
                  (lines "@@ -1,4 +1,4 @@" "-a0" "+xa0" " a1" " a2" " a3"
                         "@@ -18,3 +18,4 @@" " a17" " a18" " a19" "+y"
                         "\\ No newline at end of file")))
  (check "changes as close as twice the context share a hunk"
         (string= (line-diff-of (many-lines "a" 10) (lines "a0" "a1" "a2" "x" "a4" "a5" "a6" "a7" "a8" "y"))
                  (lines "@@ -1,10 +1,10 @@" " a0" " a1" " a2" "-a3" "+x" " a4" " a5" " a6" " a7" " a8"
                         "-a9" "+y")))
  (check "--context sets the lines around a change"
         (string= (line-diff-of (lines "a" "b" "c") (lines "a" "x" "c") "--context" "0")
                  (lines "@@ -2,1 +2,1 @@" "-b" "+x")))
  (check "a side with no lines in a hunk starts at the line before it"
         (all-true (string= (line-diff-of "" (lines "a"))
                            (lines "@@ -0,0 +1,1 @@" "+a"))
                   (string= (line-diff-of (lines "a" "b") (lines "a" "x" "b") "--context" "0")
                            (lines "@@ -1,0 +2,1 @@" "+x"))
                   (string= (line-diff-of (lines "a" "b") (lines "b") "--context" "0")
                            (lines "@@ -1,1 +0,0 @@" "-a"))))
  (check "a last line without a line feed differs from one with it"
         (string= (line-diff-of "a" (lines "a"))
                  (lines "@@ -1,1 +1,1 @@" "-a" "\\ No newline at end of file" "+a")))
  (check "past the size of its table, the lines that differ are deleted and inserted whole"
         ;; Within the table, the line m would be kept.
         (let ((shown (line-diff-of (concatenate '(vector character) (lines "m") (many-lines "a" 2000))
                                    (concatenate '(vector character) (many-lines "b" 2000) (lines "m"))
                                    "--context" "0")))
           (all-true (starts-with-p (lines "@@ -1,2001 +1,2001 @@" "-m" "-a0") shown)
                     (search (lines "-a1999" "+b0") shown)
                     (eq (search (lines " m") shown) nil))))
  (check "the lines both texts start and end with stay out of the table"
         (let ((shown (line-diff-of (concatenate '(vector character) (lines "h") (many-lines "a" 2001) (lines "z"))
                                    (concatenate '(vector character) (lines "h") (many-lines "b" 2001) (lines "z"))
                                    "--context" "1")))
           (all-true (starts-with-p (lines "@@ -1,2003 +1,2003 @@" " h" "-a0") shown)
                     (search (lines "-a2000" "+b0") shown)
                     (search (lines "+b2000" " z") shown)))))

;;; The options.

(define-group git-options
  (check "--side-by-side, --width and --colour reach the source diff"
         (let ((old (put-file "old.lisp" *git-old*))
               (new (put-file "new.lisp" *git-new*)))
           (multiple-value-bind (script base) (diff-source *git-old* *git-new*)
             (all-true
              (string= (after-line (run-git-diff "--side-by-side" "--width" "60" "--colour" old new)
                                   (format nil "+++ ~A" new))
                       (render-source-diff base script :style :side-by-side :width 60 :colour t))
              (string= (after-line (run-git-diff "--color" "--inline" old new) (format nil "+++ ~A" new))
                       (render-source-diff base script :colour t))))))
  (check "--context reaches the source diff"
         (let ((old (put-file "old.lisp" *git-old*))
               (new (put-file "new.lisp" *git-new*)))
           (string= (after-line (run-git-diff "--context" "0" old new) (format nil "+++ ~A" new))
                    (lines "Compared as Common Lisp at level 1 (layout): 1 replacement." "@@ -3,1 +3,1 @@" "  (+ x [-1-]{+2+}))"))))
  (check "--help shows the usage and returns 0"
         (multiple-value-bind (out err status) (run-git-diff "--help")
           (all-true (starts-with-p "Usage: cl-structural-diff-git" out)
                     (string= err "")
                     (eql status 0))))
  (check "-- ends the options, so a file may be named like one"
         (let ((file (put-file "--layout" "(a)")))
           (eql (nth-value 2 (run-git-diff "--" file file)) 0))))

;;; Mistakes.

(defun problem-of (&rest words)
  "What GIT-DIFF prints for WORDS, its status, and the first line it
reports."
  (multiple-value-bind (out err status) (apply #'run-git-diff words)
    (list out status (subseq err 0 (position #\Linefeed err)))))

(defun problem (line)
  "What PROBLEM-OF gives for a mistake reported as LINE."
  (list "" 2 (concatenate '(vector character) "cl-structural-diff-git: " line)))

(define-group git-mistakes
  (check "a count of words git never passes"
         (equal (mapcar (lambda (words) (apply #'problem-of words))
                        '(() ("a" "b" "c") ("1" "2" "3" "4" "5" "6" "7" "8")))
                (mapcar (lambda (count)
                          (problem (format nil "Git passes 7 or 9 words, git difftool 2, and an unmerged path 1, not ~D." count)))
                        '(0 3 8))))
  (check "an option that doesn't exist"
         (equal (problem-of "--nope" "a" "b")
                (problem "There is no option --nope.")))
  (check "an option that needs a number and has none"
         (equal (list (problem-of "--context" "x" "a" "b")
                      (problem-of "--context" "" "a" "b")
                      (problem-of "--width")
                      (problem-of "--width" "4" "a" "b"))
                (mapcar #'problem '("--context needs a number, not \"x\"."
                                  "--context needs a number, not \"\"."
                                  "--width needs a number, not nothing."
                                  "--width needs a number from 5 up."))))
  (check "a mistake in the words shows the usage after it"
         (search "Usage: cl-structural-diff-git" (nth-value 1 (run-git-diff "a" "b" "c"))))
  (check "a file that can't be read: its name, without the usage, and status 2"
         (let ((missing (namestring (scratch-file "missing.lisp"))))
           (multiple-value-bind (out err status) (run-git-diff missing missing)
             (all-true (string= out "")
                       (starts-with-p (format nil "cl-structural-diff-git: Can't read ~A: " missing) err)
                       (eq (search "Usage:" err) nil)
                       (eql status 2))))))

;;; Trials.

(define-group git-trials
  (check-trials "for pairs of texts from the generator, git difftool's form shows the source diff"
      (rng size :count 60 :max-size 12)
    (multiple-value-bind (old new) (pair-texts rng size)
      (let ((old-file (put-file "trial-old.lisp" old))
            (new-file (put-file "trial-new.lisp" new)))
        (multiple-value-bind (script base) (diff-source old new)
          (let ((view (render-source-diff base script))
                (shown (after-line (run-git-diff old-file new-file) (format nil "+++ ~A" new-file))))
            (cond ((string= old new) (string= (run-git-diff old-file new-file) ""))
                  ((= (length view) (1+ (position #\Newline view)))
                   (string= shown (lines "Only white space changed.")))
                  (t (string= shown view)))))))))

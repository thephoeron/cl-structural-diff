;;;; src/git.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The command that git calls as an external diff, as a function.
;;;; GIT-DIFF takes the words of the command line and prints what git
;;;; shows for one path: a header in git's form, then the source diff in
;;;; hunks.  The launcher bin/cl-structural-diff-git starts a Lisp and
;;;; calls it.
;;;;
;;;; Git calls an external diff with 7 words for a path that was added,
;;;; deleted or changed:
;;;;
;;;;   path old-file old-hex old-mode new-file new-hex new-mode
;;;;
;;;; with 9 for a path that was renamed or copied, the new path and git's
;;;; own header lines (similarity, rename from and to, index) added, and
;;;; with 1, the path, for a path that is unmerged.  A side that does not
;;;; exist is the file /dev/null, with "." for its hash and mode (git for
;;;; Windows names it nul, as the CI run of 2026-12-19 showed).  These are
;;;; the words of git 2.43's manual page git(1), under GIT_EXTERNAL_DIFF,
;;;; and of a run of git 2.43, which showed the 9 words of a rename that the
;;;; manual leaves out.  git difftool's form is 2 words, the old file and
;;;; the new.
;;;;
;;;; When the structural diff can't be used the command falls back, as the
;;;; plan's rule says, to a more primitive diff, and signals DIFF-FALLBACK:
;;;;
;;;;   :BINARY     a side has a NUL octet in its first 8000 octets, the
;;;;               test git itself uses: "Binary files ... differ"
;;;;   :NOT-UTF-8  a side is not well-formed UTF-8: a diff of lines, each
;;;;               octet read as one character
;;;;   :ERROR      the structural diff signalled an error: a diff of lines
;;;;
;;;; GIT-MERGE is the command git calls as a merge driver, with the words
;;;; that follow --merge: the files of the base, ours and theirs (%O %A
;;;; %B), and optionally the length of the conflict markers (%L), the path
;;;; (%P) and the three labels (%S %X %Y, which git passes from version
;;;; 2.44, by its manual page gitattributes(5)).  It writes the merge over
;;;; our file and returns 0 for a clean merge, 1 for conflicts.  It falls
;;;; back as GIT-DIFF does: a binary side keeps our file as it is, with
;;;; status 1, as git does, and a side that is not UTF-8, or a structural
;;;; merge that fails, gets a merge of lines.

(in-package #:cl-structural-diff/git)

(defparameter *usage*
  "Usage: cl-structural-diff-git [options] path old-file old-hex old-mode new-file new-hex new-mode [new-path header]
       cl-structural-diff-git [options] old-file new-file
       cl-structural-diff-git [options] path

The first form is how git calls an external diff, the second how git
difftool's command calls one, and the third is git's call for a path that
is unmerged.

Options:
  --inline        show the old text with the changes marked (the default)
  --side-by-side  show the old text and the new in two columns
  --colour        mark the changes with ANSI colours (also --color)
  --layout        mark changes of white space too
  --context N     show N lines around each change (3 unless given)
  --width N       the width of the two columns together (160 unless given)
  --help          show this text
  --              end the options
"
  "What GIT-DIFF prints for --help, and after a mistake in the words.")

(defconstant +binary-window+ 8000
  "How many octets at the start of a file are searched for a NUL octet, the
sign of a binary file, as git searches.")

;;; Mistakes in the words, and files that can't be read.

(define-condition command-problem (error)
  ((message :initarg :message :reader command-problem-message)
   (usage :initarg :usage :initform nil :reader command-problem-usage))
  (:report (lambda (condition stream)
             (write-string (command-problem-message condition) stream))))

(defun usage-problem (control &rest arguments)
  (error 'command-problem :message (apply #'format nil control arguments) :usage t))

;;; The options.

(defun count-option (name word)
  "WORD, the number given to the option NAME, as an integer."
  (let ((value (and word
                    (every #'digit-char-p word)
                    (plusp (length word))
                    (parse-integer word))))
    (or value (usage-problem "~A needs a number, not ~:[nothing~;~:*~S~]." name word))))

(defun parse-words (words)
  "Two values: a property list of the options at the start of WORDS, and
the words after them."
  (let ((options (list :style :inline :colour nil :layout nil :context 3 :width 160 :help nil)))
    (loop
      (let ((word (first words)))
        (flet ((take-number (name key)
                 (pop words)
                 (setf (getf options key) (count-option name (pop words))))
               (set-option (key value)
                 (pop words)
                 (setf (getf options key) value)))
          (cond ((null word) (return))
                ((string= word "--") (pop words) (return))
                ((string= word "--inline") (set-option :style :inline))
                ((string= word "--side-by-side") (set-option :style :side-by-side))
                ((or (string= word "--colour") (string= word "--color")) (set-option :colour t))
                ((string= word "--layout") (set-option :layout t))
                ((string= word "--help") (set-option :help t))
                ((string= word "--context") (take-number "--context" :context))
                ((string= word "--width") (take-number "--width" :width))
                ((and (> (length word) 2) (string= word "--" :end1 2))
                 (usage-problem "There is no option ~A." word))
                (t (return))))))
    (when (< (getf options :width) 5)
      (usage-problem "--width needs a number from 5 up."))
    (values options words)))

;;; Reading the two sides.

(defun dev-null-p (file)
  "True if FILE names the side git gives for a file that is not there:
/dev/null, and on Windows nul as well."
  (or (string= file "/dev/null")
      (and (intersection '(:win32 :windows :mswindows) *features*)
           (string-equal file "nul"))))

(defun read-octets (file path-parser)
  "The octets of the file named by the string FILE, made a pathname by
PATH-PARSER.  The file /dev/null is empty, on any system."
  (if (dev-null-p file)
      (make-array 0 :element-type '(unsigned-byte 8))
      (handler-case
          (with-open-file (in (funcall path-parser file) :element-type '(unsigned-byte 8))
            (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
              ;; Fewer octets than the length only if the file shrank.
              (subseq octets 0 (read-sequence octets in))))
        (error (condition)
          (error 'command-problem
                 :message (format nil "Can't read ~A: ~A" file
                                  ;; CLISP writes line feeds around the report.
                                  (string-trim '(#\Space #\Tab #\Linefeed #\Return)
                                               (princ-to-string condition))))))))

(defun binary-p (octets)
  (find 0 octets :end (min +binary-window+ (length octets))))

(defun octets-as-text (octets)
  "The string OCTETS hold, each octet one character, as ISO 8859-1 reads
them."
  (map '(vector character) #'code-char octets))

;;; The header.

(defun short-hash (hex)
  (if (string= hex ".")
      "0000000"
      (subseq hex 0 (min 7 (length hex)))))

(defun write-git-header (stream old-hex old-mode new-hex new-mode)
  "Write git's lines of a changed path for the 7 words: modes and hashes."
  (cond ((string= old-mode ".")
         (format stream "new file mode ~A~%" new-mode))
        ((string= new-mode ".")
         (format stream "deleted file mode ~A~%" old-mode))
        ((string/= old-mode new-mode)
         (format stream "old mode ~A~%new mode ~A~%" old-mode new-mode)))
  (unless (string= old-hex new-hex)
    (format stream "index ~A..~A~:[~*~; ~A~]~%"
            (short-hash old-hex) (short-hash new-hex)
            (and (string= old-mode new-mode) (string/= old-mode "."))
            old-mode)))

;;; The diff of lines, the fallback.

(defun write-line-of-diff (mark line stream)
  "Write LINE, a line from TEXT-LINES, after MARK, and a note when it has no
line feed, as diff -u does."
  (let ((open (or (zerop (length line))
                  (char/= (char line (1- (length line))) #\Linefeed))))
    (write-string mark stream)
    (write-string line stream :end (if open (length line) (1- (length line))))
    (terpri stream)
    (when open
      (format stream "\\ No newline at end of file~%"))))

(defun line-diff (old new context stream)
  "Write the diff of the lines of the texts OLD and NEW to STREAM, in hunks
with CONTEXT lines around each change, as diff -u writes them."
  (let ((xs (text-lines old))
        (ys (text-lines new)))
      (let* ((operations (line-operations xs ys))
             (count (length operations))
             (changes (loop for k below count
                            unless (eq (first (aref operations k)) :keep)
                              collect k))
             (hunks '()))
        ;; Changes closer than twice the context share a hunk.
        (dolist (k changes)
          (let ((start (max 0 (- k context)))
                (end (min count (+ k context 1))))
            (if (and hunks (<= start (cdr (first hunks))))
                (setf (cdr (first hunks)) end)
                (push (cons start end) hunks))))
        (dolist (hunk (nreverse hunks))
          (flet ((side-start (key)
                   ;; The first line of the side in the hunk, counted from
                   ;; 1, or the line before it when the side has none there.
                   (let ((first (loop for k from (car hunk) below (cdr hunk)
                                      for index = (funcall key (aref operations k))
                                      when index return index)))
                     (if first
                         (1+ first)
                         (loop for k from (1- (car hunk)) downto 0
                               for index = (funcall key (aref operations k))
                               when index return (1+ index)
                               finally (return 0)))))
                 (side-count (key)
                   (loop for k from (car hunk) below (cdr hunk)
                         count (funcall key (aref operations k)))))
            (format stream "@@ -~D,~D +~D,~D @@~%"
                    (side-start #'second) (side-count #'second)
                    (side-start #'third) (side-count #'third)))
          (loop for k from (car hunk) below (cdr hunk)
                for (kind x y) = (aref operations k)
                do (write-line-of-diff (ecase kind (:keep " ") (:delete "-") (:insert "+"))
                                       (if x (aref xs x) (aref ys y))
                                       stream))))))

;;; The command.

(defun structural-view (old new options)
  "The source diff of the texts OLD and NEW as RENDER-SOURCE-DIFF shows it
with OPTIONS."
  (multiple-value-bind (script base) (diff-source old new)
    (render-source-diff base script
                        :style (getf options :style)
                        :colour (getf options :colour)
                        :layout (getf options :layout)
                        :context (getf options :context)
                        :width (getf options :width))))

(defvar *structural-view* 'structural-view
  "The function that makes the structural diff of two texts.  The tests
bind it to one that fails, to reach the fallback no known text reaches.")

(defun write-body (stream old-octets new-octets old-label new-label options)
  "Write the diff of the two sides, after the header: nothing when they are
the same, and otherwise the file names and the diff, structural or a
fallback."
  (let ((context (getf options :context)))
    (cond ((equalp old-octets new-octets))
          ((or (binary-p old-octets) (binary-p new-octets))
           (signal 'diff-fallback :reason :binary :from :common-lisp :to :binary)
           (format stream "Binary files ~A and ~A differ~%" old-label new-label))
          (t
           (format stream "--- ~A~%+++ ~A~%" old-label new-label)
           (let ((old (handler-case (decode-utf-8 old-octets) (source-encoding-error () nil)))
                 (new (handler-case (decode-utf-8 new-octets) (source-encoding-error () nil))))
             (if (and old new)
                 (let ((shown (handler-case (funcall *structural-view* old new options)
                                (error (condition) condition))))
                   (cond ((typep shown 'condition)
                          (signal 'diff-fallback :reason :error :from :common-lisp :to :lines)
                          (format stream "The structural diff failed (~(~A~)), so this compares lines.~%"
                                  (type-of shown))
                          (line-diff old new context stream))
                         ;; The first line names the definition and the level;
                         ;; with nothing after it, only white space changed.
                         ((= (length shown) (1+ (position #\Newline shown)))
                          (format stream "Only white space changed.~%"))
                         (t (write-string shown stream))))
                 (progn
                   (signal 'diff-fallback :reason :not-utf-8 :from :common-lisp :to :lines)
                   (format stream "Not UTF-8, so this compares lines.~%")
                   (line-diff (or old (octets-as-text old-octets))
                              (or new (octets-as-text new-octets))
                              context stream))))))))

(defun git-diff (words &key (stream *standard-output*) (error-stream *error-output*)
                         (path-parser #'pathname))
  "Do what the command cl-structural-diff-git does with the words WORDS, a
list of strings: write to STREAM the diff of one path as git calls an
external diff, and return the exit status, 0 or 2.

The options come first: --inline or --side-by-side, --colour, --layout,
--context N and --width N, as RENDER-SOURCE-DIFF takes them, --help for
the usage, and -- to end them.  Then git's 7 words (path old-file old-hex
old-mode new-file new-hex new-mode), or 9 for a rename or copy (with the
new path and git's header lines), or 1 for an unmerged path, or git
difftool's 2 (old-file new-file).  A file named /dev/null is a side that
does not exist.  PATH-PARSER makes a pathname of a file's name; the
launcher passes one that reads it as the system writes it.

A file that git can't diff as Common Lisp source is shown more primitively,
with DIFF-FALLBACK signalled: a binary file as \"Binary files ... differ\",
and a file that is not UTF-8, or whose structural diff fails, as a diff
of its lines.  A mistake in the words, or a file that can't be read, is
reported to ERROR-STREAM, and the status is 2; otherwise it is 0, even when
the files differ, because git takes any other status as a failure."
  (handler-case
      (multiple-value-bind (options words) (parse-words words)
        (when (getf options :help)
          (write-string *usage* stream)
          (return-from git-diff 0))
        (flet ((labelled (prefix name file)
                 (if (dev-null-p file) "/dev/null" (concatenate '(vector character) prefix name))))
          (case (length words)
            (1
             (format stream "* Unmerged path ~A~%" (first words)))
            (2
             (destructuring-bind (old-file new-file) words
               (write-body stream
                           (read-octets old-file path-parser)
                           (read-octets new-file path-parser)
                           (labelled "" old-file old-file)
                           (labelled "" new-file new-file)
                           options)))
            ((7 9)
             (destructuring-bind (path old-file old-hex old-mode new-file new-hex new-mode
                                  &optional (new-path path) header)
                 words
               (let ((old-octets (read-octets old-file path-parser))
                     (new-octets (read-octets new-file path-parser))
                     (old-label (labelled "a/" path old-file))
                     (new-label (labelled "b/" new-path new-file)))
                 (format stream "diff --git a/~A b/~A~%" path new-path)
                 (if header
                     (progn
                       (write-string header stream)
                       (unless (and (plusp (length header))
                                    (char= (char header (1- (length header))) #\Linefeed))
                         (terpri stream)))
                     (write-git-header stream old-hex old-mode new-hex new-mode))
                 (write-body stream old-octets new-octets old-label new-label options))))
            (t
             (usage-problem "Git passes 7 or 9 words, git difftool 2, and an unmerged path 1, not ~D."
                            (length words)))))
        0)
    (command-problem (problem)
      (format error-stream "cl-structural-diff-git: ~A~%" (command-problem-message problem))
      (when (command-problem-usage problem)
        (format error-stream "~%~A" *usage*))
      2)))

;;; The merge driver.

(defparameter *merge-usage*
  "Usage: cl-structural-diff-git --merge [options] base ours theirs [size [path [base-label ours-label theirs-label]]]

This is how git calls a merge driver configured as
  cl-structural-diff-git --merge %O %A %B %L %P %S %X %Y
The merged text is written over the file ours.  The exit status is 0 for
a clean merge, 1 when conflict markers were written or a side is binary,
and 2 for a mistake in the words or a file that can't be read or written.

Options:
  --diff3  show the base's lines in each conflict too
  --help   show this text
  --       end the options
"
  "What GIT-MERGE prints for --help, and after a mistake in the words.")

(defun merge-text-lines (base ours theirs style size labels)
  "The merge of the lines of the texts BASE, OURS and THEIRS, as diff3
merges them.  Two values: the merged text, with conflict markers, and
how many conflicts it holds."
  (let ((count 0))
    (values (with-output-to-string (out nil :element-type 'character)
              (setf count (write-merged (merge-lines (text-lines base) (text-lines ours)
                                                     (text-lines theirs))
                                        out :style style :marker-size size
                                            :base-label (first labels)
                                            :ours-label (second labels)
                                            :theirs-label (third labels))))
            count)))

(defun structural-merge (base ours theirs style size labels)
  "The source merge of the texts BASE, OURS and THEIRS, as MERGE-SOURCE
makes it.  Two values: the merged text, and how many conflicts it holds."
  (multiple-value-bind (text conflicts count)
      (merge-source base ours theirs :style style :marker-size size
                                     :base-label (first labels)
                                     :ours-label (second labels)
                                     :theirs-label (third labels))
    (declare (ignore conflicts))
    (values text count)))

(defvar *structural-merge* 'structural-merge
  "The function that makes the structural merge of three texts.  The tests
bind it to one that fails, to reach the fallback no known text reaches.")

(defun write-octets (file octets path-parser)
  "Write OCTETS over the file named by the string FILE."
  (handler-case
      (with-open-file (out (funcall path-parser file) :direction :output
                                                      :element-type '(unsigned-byte 8)
                                                      :if-exists :supersede
                                                      :if-does-not-exist :create)
        (write-sequence octets out))
    (error (condition)
      (error 'command-problem
             :message (format nil "Can't write ~A: ~A" file
                              (string-trim '(#\Space #\Tab #\Linefeed #\Return)
                                           (princ-to-string condition)))))))

(defun git-merge (words &key (stream *standard-output*) (error-stream *error-output*)
                          (path-parser #'pathname))
  "Do what the command cl-structural-diff-git --merge does with the words
WORDS, a list of strings, that follow --merge: merge three versions of one
file as git calls a merge driver, write the result over our file, and
return the exit status: 0 for a clean merge, 1 when conflicts were
written, and 2 for a mistake in the words or a file that can't be read or
written.

The options come first: --diff3 to show the base's lines in each
conflict, --help for the usage, and -- to end them.  Then git's words:
the files of the base, of ours and of theirs (%O %A %B), and optionally
the length of the conflict markers (%L, 7 unless given), the path (%P),
and the labels of the base, ours and theirs (%S %X %Y, which git passes
from version 2.44).  The labels are \"base\", \"ours\" and \"theirs\" unless
given; a label that is still %S, %X or %Y, as git before 2.44 leaves it,
counts as not given.  PATH-PARSER makes a pathname of a file's name.

A file that can't be merged as Common Lisp source is merged more
primitively, with DIFF-FALLBACK signalled: when a side is binary our file
is kept as it is and the status is 1, as git does; and when a side is not
UTF-8, or the structural merge fails, the lines are merged as diff3
merges them.  STREAM gets the usage for --help; mistakes and the files
that couldn't be read or written go to ERROR-STREAM."
  (handler-case
      (let ((style :merge))
        (loop
          (let ((word (first words)))
            (cond ((null word) (return))
                  ((string= word "--") (pop words) (return))
                  ((string= word "--diff3") (pop words) (setf style :diff3))
                  ((string= word "--help")
                   (write-string *merge-usage* stream)
                   (return-from git-merge 0))
                  ((and (> (length word) 2) (string= word "--" :end1 2))
                   (usage-problem "There is no option ~A for --merge." word))
                  (t (return)))))
        (unless (<= 3 (length words) 8)
          (usage-problem "Git passes a merge driver 3 to 8 words, not ~D." (length words)))
        (destructuring-bind (base-file ours-file theirs-file &optional size-word path
                             (base-label "base") (ours-label "ours") (theirs-label "theirs"))
            words
          (declare (ignore path))
          (let ((size (if size-word (count-option "The marker size" size-word) 7))
                ;; Git before 2.44 passes %S, %X and %Y as they are.
                (label-list (mapcar (lambda (label default)
                                      (if (member label '("%S" "%X" "%Y") :test #'string=)
                                          default
                                          label))
                                    (list base-label ours-label theirs-label)
                                    '("base" "ours" "theirs")))
                (base-octets (read-octets base-file path-parser))
                (ours-octets (read-octets ours-file path-parser))
                (theirs-octets (read-octets theirs-file path-parser)))
            (when (zerop size)
              (usage-problem "The marker size needs a number from 1 up."))
            (if (some #'binary-p (list base-octets ours-octets theirs-octets))
                (progn
                  (signal 'diff-fallback :reason :binary :from :common-lisp :to :binary)
                  (format error-stream "cl-structural-diff-git: ~A is binary, so ours is kept.~%"
                          ours-file)
                  1)
                (let ((texts (mapcar (lambda (octets)
                                       (handler-case (decode-utf-8 octets)
                                         (source-encoding-error () nil)))
                                     (list base-octets ours-octets theirs-octets))))
                  (multiple-value-bind (text count)
                      (if (every #'identity texts)
                          (let ((merged (multiple-value-list
                                         (handler-case (apply *structural-merge*
                                                              (append texts (list style size label-list)))
                                           (error (condition) condition)))))
                            (if (typep (first merged) 'condition)
                                (progn
                                  (signal 'diff-fallback :reason :error :from :common-lisp :to :lines)
                                  (apply #'merge-text-lines (append texts (list style size label-list))))
                                (values-list merged)))
                          (progn
                            (signal 'diff-fallback :reason :not-utf-8 :from :common-lisp :to :lines)
                            (multiple-value-bind (text count)
                                (merge-text-lines (octets-as-text base-octets)
                                                  (octets-as-text ours-octets)
                                                  (octets-as-text theirs-octets)
                                                  style size label-list)
                              (values (map '(vector (unsigned-byte 8)) #'char-code text) count))))
                    (write-octets ours-file (if (stringp text) (encode-utf-8 text) text) path-parser)
                    (if (zerop count) 0 1)))))))
    (command-problem (problem)
      (format error-stream "cl-structural-diff-git: ~A~%" (command-problem-message problem))
      (when (command-problem-usage problem)
        (format error-stream "~%~A" *merge-usage*))
      2)))

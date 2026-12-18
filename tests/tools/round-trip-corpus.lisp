;;;; tests/tools/round-trip-corpus.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The round trip of the source front end over real code: a seeded sample
;;;; of the projects of the latest Quicklisp dist, read as data and never
;;;; loaded.
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/round-trip-corpus.lisp \
;;;;        [count [seed]]
;;;;
;;;; It reads the dist's list of releases, draws COUNT of them (200 by
;;;; default) with the test harness's generator seeded with SEED (20261218
;;;; by default), downloads each archive into .corpus/ at the top of the
;;;; checkout, checks its MD5 against the dist's list, and unpacks it.  Then
;;;; it reads every .lisp, .lsp, .cl and .asd file of the sample with
;;;; READ-SOURCE-FILE and writes it back with WRITE-SOURCE.  It prints how
;;;; many files there were, how many round-tripped, how many are not
;;;; UTF-8, how many have opaque regions and for which reasons, and every
;;;; file that did not round-trip or that made the reader fail.  It exits
;;;; with status 0 only when every UTF-8 file round-tripped.
;;;;
;;;; It runs on SBCL only: it uses SB-EXT:RUN-PROGRAM for curl and tar and
;;;; the contrib module sb-md5, so it needs curl, tar and a network.  The
;;;; archives stay in .corpus/, which git ignores; the script reuses one
;;;; whose MD5 matches.  No third-party code goes into the repository.

(require "asdf")
(require "sb-md5")

(defpackage #:cl-structural-diff/corpus
  (:use #:cl))
(in-package #:cl-structural-diff/corpus)

(defparameter *root*
  (make-pathname :name nil :type nil :version nil
                 :directory (butlast (pathname-directory *load-truename*) 2)
                 :defaults *load-truename*)
  "The top of the checkout: two directories above this file.")

(push *root* asdf:*central-registry*)
(handler-bind ((warning #'muffle-warning))
  (asdf:load-system "cl-structural-diff/tests"))

(defparameter *dist-url* "https://beta.quicklisp.org/dist/quicklisp.txt"
  "Where the latest Quicklisp dist describes itself.")

(defparameter *corpus* (merge-pathnames ".corpus/" *root*)
  "Where the archives are kept and unpacked.")

(defun argument (index default)
  "The command-line argument after the script at INDEX, from 0, read as an
integer, or DEFAULT."
  (let ((arguments (rest (member "--end-toplevel-options" sb-ext:*posix-argv* :test #'string=))))
    (unless arguments
      ;; With --load the arguments that are not options come last.
      (setf arguments (remove-if (lambda (argument) (char= (char argument 0) #\-))
                                 (rest (member-if (lambda (argument) (search "round-trip-corpus" argument))
                                                  sb-ext:*posix-argv*)))))
    (let ((text (nth index arguments)))
      (if text (parse-integer text) default))))

(defun run (program &rest arguments)
  "Run PROGRAM with ARGUMENTS and return its output as a string.  A
non-zero exit status is an error."
  (let* ((output (make-string-output-stream))
         (process (sb-ext:run-program program arguments :search t :output output :error nil)))
    (unless (zerop (sb-ext:process-exit-code process))
      (error "~A ~{~A~^ ~} exited with status ~D." program arguments
             (sb-ext:process-exit-code process)))
    (get-output-stream-string output)))

(defun fetch (url)
  "The text at URL."
  (run "curl" "-sS" "-L" "--max-time" "120" url))

(defun https (url)
  "URL with http: made https:."
  (if (eql 0 (search "http:" url))
      (concatenate 'string "https:" (subseq url 5))
      url))

(defun field (text name)
  "The value of the line NAME: in TEXT."
  (with-input-from-string (in text)
    (loop for line = (read-line in nil)
          while line
          when (eql 0 (search (concatenate 'string name ": ") line))
            return (subseq line (+ (length name) 2)))))

(defun words (line)
  "The words of LINE, split at spaces."
  (loop with start = 0
        for end = (position #\Space line :start start)
        collect (subseq line start end)
        while end
        do (setf start (1+ end))))

(defun releases ()
  "Two values: the dist's releases, each a list of the words of its line,
and the dist's version."
  (let* ((info (fetch *dist-url*))
         (index (fetch (https (field info "release-index-url")))))
    (values (with-input-from-string (in index)
              (loop for line = (read-line in nil)
                    while line
                    unless (or (zerop (length line)) (char= (char line 0) #\#))
                      collect (words line)))
            (field info "version"))))

(defun sample (releases count seed)
  "COUNT of RELEASES drawn without replacement by the harness's generator
seeded with SEED, in the order of the list."
  (let ((rng (cl-structural-diff/harness:make-rng seed))
        (pool (coerce releases 'vector))
        (chosen '()))
    (dotimes (i (min count (length pool)))
      (let ((j (+ i (cl-structural-diff/harness:rng-below rng (- (length pool) i)))))
        (rotatef (aref pool i) (aref pool j))
        (push (aref pool i) chosen)))
    (sort chosen #'string< :key #'first)))

(defun md5-hex (pathname)
  "The MD5 of the file PATHNAME, in lower-case hexadecimal."
  (format nil "~(~{~2,'0X~}~)" (coerce (sb-md5:md5sum-file pathname) 'list)))

(defun unpack (release)
  "Download the archive of RELEASE, check its MD5, unpack it, and return
the directory it unpacks to."
  (destructuring-bind (project url size md5 sha1 prefix &rest systems) release
    (declare (ignore project size sha1 systems))
    (let ((archive (merge-pathnames (concatenate 'string prefix ".tgz") *corpus*))
          (directory (merge-pathnames (concatenate 'string prefix "/") *corpus*)))
      (ensure-directories-exist archive)
      (unless (and (probe-file archive) (string= (md5-hex archive) md5))
        (run "curl" "-sS" "-L" "--max-time" "300" "-o" (namestring archive) (https url))
        (unless (string= (md5-hex archive) md5)
          (error "The MD5 of ~A does not match the dist's." (file-namestring archive))))
      (unless (probe-file directory)
        (run "tar" "-xzf" (namestring archive) "-C" (namestring *corpus*)))
      directory)))

(defun source-files (directory)
  "The files of Lisp source under DIRECTORY."
  (loop for type in '("lisp" "lsp" "cl" "asd")
        append (directory (merge-pathnames (make-pathname :directory '(:relative :wild-inferiors)
                                                          :name :wild :type type)
                                           directory))))

(defun main ()
  (let ((count (argument 0 200))
        (seed (argument 1 20261218))
        (files 0) (round-tripped 0) (not-utf-8 0) (with-opaque 0) (octets 0)
        (reasons (make-hash-table))
        (failures '())
        (opaque-files '())
        (start (get-internal-real-time)))
    (multiple-value-bind (releases version) (releases)
      (let ((chosen (sample releases count seed)))
        (format t "~&Quicklisp dist ~A: ~D releases, ~D drawn with seed ~D.~%"
                version (length releases) (length chosen) seed)
        (dolist (release chosen)
          (dolist (file (source-files (unpack release)))
            (incf files)
            (incf octets (with-open-file (in file :element-type '(unsigned-byte 8)) (file-length in)))
            (let ((opaque 0))
              (handler-case
                  (handler-bind ((cl-structural-diff:diff-fallback
                                   (lambda (condition)
                                     (incf opaque)
                                     (incf (gethash (cl-structural-diff:diff-fallback-reason condition)
                                                    reasons 0)))))
                    (multiple-value-bind (tree text) (cl-structural-diff:read-source-file file)
                      (if (string= (cl-structural-diff:write-source tree) text)
                          (incf round-tripped)
                          (push (list (enough-namestring file *corpus*) "did not round-trip")
                                failures))
                      (when (plusp opaque)
                        (incf with-opaque)
                        (push (list (enough-namestring file *corpus*) opaque) opaque-files))))
                (cl-structural-diff:source-encoding-error ()
                  (incf not-utf-8))
                (error (condition)
                  (push (list (enough-namestring file *corpus*) (princ-to-string condition))
                        failures))))))))
    (format t "~&Files: ~D (~,1F MB)~%Round-tripped: ~D~%Not UTF-8: ~D~%With opaque regions: ~D~%"
            files (/ octets 1048576.0) round-tripped not-utf-8 with-opaque)
    (format t "~&Opaque regions by reason:~{ ~(~A~) ~D~}~%"
            (let ((pairs '()))
              (maphash (lambda (reason count) (push count pairs) (push reason pairs)) reasons)
              pairs))
    (format t "~&Files with the most opaque regions:~%~:{  ~A: ~D~%~}"
            (subseq (sort opaque-files #'> :key #'second) 0 (min 15 (length opaque-files))))
    (format t "~&Failures: ~D~%~:{  ~A: ~A~%~}" (length failures) (reverse failures))
    (format t "~&Seconds: ~,1F~%" (/ (- (get-internal-real-time) start) internal-time-units-per-second))
    (finish-output)
    (sb-ext:exit :code (if failures 1 0))))

(main)

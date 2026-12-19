;;;; tests/tools/quicklisp.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; What the two corpus tools share: they load the library and its tests
;;;; from this checkout, read Quicklisp dists, draw a seeded sample of their
;;;; releases, and download and unpack archives into .corpus/ with their
;;;; MD5 checked.  Nothing is loaded or evaluated from an archive.
;;;;
;;;; It runs on SBCL only: it uses SB-EXT:RUN-PROGRAM for curl and tar and
;;;; the contrib module sb-md5.  Load it with LOAD; round-trip-corpus.lisp
;;;; and diff-corpus.lisp do.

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
  ;; SBCL takes the options it knows out of *POSIX-ARGV*, --load and its
  ;; file included, and leaves the name it was started by and the rest.
  (let* ((arguments (remove-if (lambda (argument)
                                 (and (plusp (length argument)) (char= (char argument 0) #\-)))
                               (rest sb-ext:*posix-argv*)))
         (text (nth index arguments)))
    (if text (parse-integer text) default)))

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

(defparameter *versions-url* "https://beta.quicklisp.org/dist/quicklisp-versions.txt"
  "Where Quicklisp lists every version of its dist.")

(defun versions ()
  "Every version of the Quicklisp dist, oldest first, each a list of its
name and the address of its description."
  (with-input-from-string (in (fetch *versions-url*))
    (loop for line = (read-line in nil)
          while line
          unless (zerop (length line))
            collect (words line))))

(defun releases-of (distinfo-url)
  "The releases of the dist described at DISTINFO-URL, each a list of the
words of its line."
  (let ((index (fetch (https (field (fetch (https distinfo-url)) "release-index-url")))))
    (with-input-from-string (in index)
      (loop for line = (read-line in nil)
            while line
            unless (or (zerop (length line)) (char= (char line 0) #\#))
              collect (words line)))))

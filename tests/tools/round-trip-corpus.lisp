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

(load (merge-pathnames "quicklisp.lisp" *load-truename*))
(in-package #:cl-structural-diff/corpus)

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

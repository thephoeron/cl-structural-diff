;;;; tests/tools/examples.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; Makes the example pages of the documentation site, docs/examples/,
;;;; from this repository's own history, and the stylesheet they use:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/examples.lisp
;;;;
;;;; Each page shows one diff, or one merge, of a Lisp file as it was at
;;;; commits of this repository, as RENDER-HTML or RENDER-MERGE-HTML shows
;;;; it.  The pages use the default layout of the site's theme, and link
;;;; docs/assets/css/cl-structural-diff.css, which is the library's own
;;;; stylesheet, HTML-STYLESHEET.  The script writes every page over, so
;;;; continuous integration runs it and fails when a page it wrote differs
;;;; from the one committed: then the library shows those diffs
;;;; differently, and the pages are to be made again and committed.
;;;;
;;;; It reads the files with git, so it needs the checkout's whole
;;;; history and git on the PATH.  Running git is outside the standard, so
;;;; it uses SBCL's SB-EXT:RUN-PROGRAM, and the script runs on SBCL only.

(require "asdf")

(defpackage #:cl-structural-diff/examples
  (:use #:cl))

(in-package #:cl-structural-diff/examples)

(defparameter *root*
  (make-pathname :name nil :type nil :version nil
                 :directory (butlast (pathname-directory *load-truename*) 2)
                 :defaults *load-truename*)
  "The top of the checkout: two directories above this file.")

(push *root* asdf:*central-registry*)
(let ((*error-output* (make-broadcast-stream)))
  (asdf:load-system "cl-structural-diff"))

(defparameter *commits* "https://github.com/thephoeron/cl-structural-diff/commit/"
  "Where a commit of this repository is shown on GitHub.")

;;; The pages.  A diff page is
;;;
;;;   (:diff name title commit file style text)
;;;
;;; the diff of FILE from the commit before COMMIT to COMMIT.  A merge page
;;; is
;;;
;;;   (:merge name title (ours base theirs) file text)
;;;
;;; the merge of FILE as it was at the commits OURS and THEIRS, each made
;;; from the commit BASE.  TEXT is the paragraphs said before the view, in
;;; HTML.

(defparameter *pages*
  '((:diff "rename" "A rename" "8a6f283" "tests/generators/edits.lisp" :inline
     "<p>Commit 8a6f283 renamed a function of the test generators,
<code>edit-tree</code>, to <code>edited-tree</code>.  Each place where the
name is used is one change, and the comment and the documentation string
that name it show as changed text.  Nothing else in the file changed, so
nothing else is marked.</p>")
    (:diff "git-merge" "A form put around another" "e5edabe" "bin/git-diff.lisp" :inline
     "<p>Commit e5edabe taught the script the git command runs to call the
merge as well as the diff.  An <code>if</code> was put around the name of
the function to call, so <code>\"GIT-DIFF\"</code> shows as moved into the
new form, and the comment at the top of the file shows as changed.</p>")
    (:diff "packages" "New packages, side by side" "0a77e44" "src/package.lisp" :side-by-side
     "<p>Commit 0a77e44 added the package of the source diff to the
library's packages.  The new package is an insertion, and one form that
moved from one package to another shows as a move.  This page shows the
two versions side by side.</p>")
    (:merge "merge-packages" "A merge with a conflict" ("989ff6f" "0a77e44" "02928ec")
     "src/package.lisp"
     "<p>This repository's history has no merge in which both sides changed
a Lisp file, so this page shows the merge that <code>git cherry-pick</code>
makes: commit 02928ec put onto the file as it was at commit 989ff6f, an
older version.  The base is the file before 02928ec, at commit 0a77e44.
Ours, the older version, lacks what 0a77e44 added, so those forms show as
taken away by ours (<code>o</code>).  Theirs, 02928ec, added the package
of the git command (<code>t</code>).  Both sides changed the same lines of
the package of the source front end, which is a conflict.</p>")
    (:merge "merge-conditions" "A merge of one file's conditions" ("b1bace0" "728f922" "989ff6f")
     "src/conditions.lisp"
     "<p>As on <a href=\"merge-packages.html\">the merge with a conflict</a>,
this is the merge <code>git cherry-pick</code> makes: commit 989ff6f put
onto the file as it was at commit b1bace0.  Ours lacks the condition
<code>edit-error</code>, which the base has, and theirs adds the
condition <code>source-encoding-error</code>.  The comment at the top of
the file lists the conditions, and both sides changed it, so it is a
conflict.</p>"))
  "The example pages, in the order of the index.")

;;; Files.

(defun under (relative)
  "The pathname RELATIVE, a string, under the top of the checkout."
  (merge-pathnames relative *root*))

(defun write-text (text relative)
  "Write TEXT, in UTF-8 with line feeds, as the whole of the file RELATIVE."
  (let ((pathname (under relative)))
    (ensure-directories-exist pathname)
    (with-open-file (out pathname :direction :output :if-exists :supersede
                                  :external-format :utf-8)
      (write-string text out))
    relative))

(defun git-file (commit file)
  "The text of FILE at COMMIT, as git shows it, decoded as UTF-8."
  (let ((text (with-output-to-string (out)
                (let ((process (sb-ext:run-program "git" (list "show" (format nil "~A:~A" commit file))
                                                   :search t :directory (namestring *root*)
                                                   :output out :error nil
                                                   :external-format :utf-8)))
                  (unless (eql (sb-ext:process-exit-code process) 0)
                    (error "git could not show ~A at ~A." file commit))))))
    text))

(defun hash (commit &optional short)
  "The hash of COMMIT, whole, or its first seven digits when SHORT is true."
  (string-trim '(#\Newline)
               (with-output-to-string (out)
                 (sb-ext:run-program "git" (list "rev-parse" (if short "--short=7" "--verify") commit)
                                     :search t :directory (namestring *root*) :output out))))

(defun escape (text)
  "TEXT with &, < and > as character references."
  (with-output-to-string (out)
    (loop for char across text
          do (case char
               (#\& (write-string "&amp;" out))
               (#\< (write-string "&lt;" out))
               (#\> (write-string "&gt;" out))
               (t (write-char char out))))))

;;; A page.

(defun page (title text sources view)
  "The text of a page: front matter for the theme's default layout, the
link to the stylesheet, TEXT, a list of SOURCES, each (label commit file),
and VIEW, the HTML of the diff or the merge, which the site's template
language is told to leave as it is."
  (with-output-to-string (out)
    (format out "---~%layout: default~%title: ~A~%---~%~%" title)
    (format out "<link rel=\"stylesheet\" href=\"../assets/css/cl-structural-diff.css\">~%~%")
    (format out "<h2>~A</h2>~%~%~A~%~%<ul>~%" (escape title) text)
    (loop for (label commit file) in sources
          do (format out "<li>~A: <code>~A</code> at <a href=\"~A~A\">~A</a></li>~%"
                     label (escape file) *commits* (hash commit) (hash commit t)))
    (format out "</ul>~%~%{% raw %}~%~A{% endraw %}~%~%" view)
    (format out "<p><a href=\"index.html\">All the examples</a></p>~%")))

(defun diff-page (title commit file style text)
  (let* ((old (git-file (format nil "~A^" commit) file))
         (new (git-file commit file))
         (view (cl-structural-diff:render-html old (cl-structural-diff:diff-source old new)
                                               :style style :page nil)))
    (page title text
          (list (list "Old" (format nil "~A^" commit) file) (list "New" commit file))
          view)))

(defun merge-page (title commits file text)
  (destructuring-bind (ours base theirs) commits
    (let ((view (cl-structural-diff:render-merge-html (git-file base file) (git-file ours file)
                                                      (git-file theirs file)
                                                      :page nil)))
      (page title text
            (list (list "Base" base file) (list "Ours" ours file) (list "Theirs" theirs file))
            view))))

(defun index (pages)
  "The text of docs/examples/index.md, which lists PAGES."
  (with-output-to-string (out)
    (format out "# Examples~%~%")
    (format out "Diffs and merges of this repository's own Lisp files, as the library~%")
    (format out "shows them in HTML. `tests/tools/examples.lisp` makes these pages from~%")
    (format out "the history, and continuous integration checks that they are up to date.~%~%")
    (dolist (entry pages)
      (destructuring-bind (kind name title &rest rest) entry
        (declare (ignore rest))
        (format out "- [~A](~A.html): ~A~%" title name
                (if (eq kind :diff) "a diff" "a merge"))))))

;;; Making them.

(defun main ()
  (write-text (cl-structural-diff:html-stylesheet) "docs/assets/css/cl-structural-diff.css")
  (dolist (entry *pages*)
    (destructuring-bind (kind name title &rest rest) entry
      (write-text (ecase kind
                    (:diff (destructuring-bind (commit file style text) rest
                             (diff-page title commit file style text)))
                    (:merge (destructuring-bind (commits file text) rest
                              (merge-page title commits file text))))
                  (format nil "docs/examples/~A.html" name))
      (format t "~&docs/examples/~A.html~%" name)))
  (write-text (index *pages*) "docs/examples/index.md")
  (format t "~&docs/examples/index.md~%docs/assets/css/cl-structural-diff.css~%EXAMPLES-WRITTEN~%"))

(handler-case (progn (main) (finish-output) (sb-ext:exit :code 0))
  (serious-condition (condition)
    (format *error-output* "~&Examples failed: ~A~%" condition)
    (finish-output *error-output*)
    (sb-ext:exit :code 1)))

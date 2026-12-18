;;;; tests/harness/exports.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The check behind "every exported symbol has a test".  The suite keeps
;;;; a table that names, for every exported symbol, the groups and
;;;; self-tests that test it (tests/export-table.lisp).  EXPORT-PROBLEMS
;;;; walks the external symbols of the packages against that table, so an
;;;; export without a test fails the suite.  It also reads the body of
;;;; each test the table names, so a test listed for a symbol it never
;;;; mentions fails the suite too.

(in-package #:cl-structural-diff/harness)

(defun external-symbols (package)
  "The external symbols of PACKAGE, as a new list sorted by name."
  (let ((symbols '()))
    (do-external-symbols (symbol package)
      (push symbol symbols))
    (sort symbols #'string< :key #'symbol-name)))

(defun mentions-p (symbol tree)
  "True if SYMBOL occurs in TREE, a tree of conses.  Only conses are
walked: a symbol inside a string, a vector or a backquoted form may not be
found."
  (if (consp tree)
      (or (mentions-p symbol (car tree))
          (mentions-p symbol (cdr tree)))
      (eq symbol tree)))

(defun export-problems (packages table &key (groups *groups*) (self-tests *self-tests*))
  "What is wrong between the external symbols of PACKAGES and TABLE, as a
list of lines; the empty list if nothing is.  TABLE is a list of entries,
each a symbol followed by the names of the groups (symbols) and self-tests
(strings) of GROUPS and SELF-TESTS that test it.  It is a problem when an
external symbol has no entry, when an entry's symbol is not external in any
of PACKAGES, when an entry names no test, when it names a test that does
not exist, and when a test it names never mentions the symbol."
  (let ((exported (remove-duplicates (loop for package in packages
                                           append (external-symbols package))))
        (problems '()))
    (flet ((problem (control &rest arguments)
             (push (apply #'format nil control arguments) problems)))
      (dolist (symbol exported)
        (unless (assoc symbol table)
          (problem "~S is exported and has no entry in the table" symbol)))
      (dolist (entry table)
        (let ((symbol (first entry)))
          (unless (member symbol exported)
            (problem "the table lists ~S, which is not exported" symbol))
          (unless (rest entry)
            (problem "the entry for ~S names no test" symbol))
          (dolist (name (rest entry))
            (let ((test (find-test name :groups groups :self-tests self-tests)))
              (cond ((null test)
                     (problem "the entry for ~S names ~S, which is not a group or a self-test"
                              symbol name))
                    ((not (mentions-p symbol (third test)))
                     (problem "~S is listed for ~S and never mentions it" name symbol))))))))
    (reverse problems)))

;;;; cl-structural-diff.asd

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

(asdf:defsystem "cl-structural-diff"
  :description "Structural diff, patch and merge for Lisp code and other trees, in portable Common Lisp with no dependencies."
  :version "0.1.0"
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@protonmail.com>"
  :license "MIT"
  :homepage "https://github.com/thephoeron/cl-structural-diff"
  :source-control (:git "https://github.com/thephoeron/cl-structural-diff.git")
  :bug-tracker "https://github.com/thephoeron/cl-structural-diff/issues"
  :depends-on ()
  :components ((:module "src"
                :serial t
                :components ((:file "package")
                             (:file "conditions")
                             (:file "nodes")
                             (:file "in-memory")
                             (:file "source")
                             (:file "matching")
                             (:file "edits")
                             (:file "source-diff")
                             (:file "description")
                             (:file "rendering")
                             (:file "text")
                             (:file "html")
                             (:file "checks")
                             (:file "merge")
                             (:file "merge-view")
                             (:file "git")
                             (:file "cl-structural-diff"))))
  :in-order-to ((asdf:test-op (asdf:test-op "cl-structural-diff/tests"))))

;;; The test system depends on the library and on nothing else: it brings
;;; its own harness (tests/harness/) and its own generators of random trees
;;; and edits (tests/generators/), in plain ANSI Common Lisp.  Its TEST-OP
;;; is written without UIOP for the same reason.
(asdf:defsystem "cl-structural-diff/tests"
  :description "The tests of cl-structural-diff, with their own harness and no dependencies."
  :version "0.1.0"
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@protonmail.com>"
  :license "MIT"
  :depends-on ("cl-structural-diff")
  :pathname "tests/"
  :serial t
  :components ((:module "harness"
                :serial t
                :components ((:file "package")
                             (:file "random")
                             (:file "harness")
                             (:file "exports")))
               (:module "generators"
                :serial t
                :components ((:file "package")
                             (:file "trees")
                             (:file "edits")
                             (:file "source")))
               (:file "package")
               (:file "support")
               (:file "self-tests")
               (:file "bootstrap")
               (:file "conditions")
               (:file "nodes")
               (:file "in-memory")
               (:file "matching")
               (:file "edits")
               (:file "rendering")
               (:file "properties")
               (:file "tree-generators")
               (:file "source")
               (:file "source-generators")
               (:file "source-diff")
               (:file "git")
               (:file "merge")
               (:file "output-targets")
               (:file "merge-view")
               (:file "packages")
               (:file "strings")
               (:file "system")
               (:file "export-table")
               (:file "suite"))
  :perform (asdf:test-op (operation system)
             (funcall (intern "TEST-ALL" (find-package "CL-STRUCTURAL-DIFF/TESTS")))))

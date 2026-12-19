;;;; tests/tools/unreached-branches.lisp

;;;; The branches the tests can't reach, each with its reason.  The coverage
;;;; script (tests/tools/coverage.lisp) reads this file as data.  It fails
;;;; when sb-cover reports a branch that is not fully taken and is not
;;;; listed here, and when an entry here no longer matches such a branch.
;;;;
;;;; The file holds one list.  Each entry is a list of three strings:
;;;;
;;;;   ("the file, from the top of the checkout"
;;;;    "the source line the branch starts on, without the spaces around it"
;;;;    "why no test can take the branch both ways")
;;;;
;;;; Coverage is measured on SBCL, whose characters reach #x10FFFF and
;;;; whose structure readers keep their documentation.  The branches below
;;;; are taken the other way only where characters stop at #xFFFF, as on
;;;; ABCL and CMUCL, or where a structure's reader keeps no documentation,
;;;; as on ECL and CLISP, so the tests take them both ways only across the
;;;; seven Lisps of CI and not on SBCL alone.

(("tests/packages.lisp"
  "(and (fboundp symbol) (not (readers-keep-documentation-p)))))"
  "A function is let off having documentation only where a structure's reader keeps none, as on ECL and CLISP, which SBCL's does.")
 ("src/source.lisp"
  "(if (< code char-code-limit)"
  "A code point decoded from UTF-8 is past the last character only where characters stop at #xFFFF, which SBCL's don't.")
 ("src/source.lisp"
  "(when (and (<= #xD800 code #xDBFF) (< index length)"
  "A string holds a surrogate pair, which encode-utf-8 joins, only where characters stop at #xFFFF, which SBCL's don't.")
 ("src/source.lisp"
  "(<= #xDC00 (char-code (char string index)) #xDFFF))"
  "A string holds a surrogate pair, which encode-utf-8 joins, only where characters stop at #xFFFF, which SBCL's don't.")
 ("tests/generators/source.lisp"
  "(if (< code char-code-limit)"
  "A code point of the generator's pools is past the last character only where characters stop at #xFFFF, which SBCL's don't.")
 ("tests/source-diff.lisp"
  "((and (<= #xD800 (char-code char) #xDBFF) (< (1+ index) n)"
  "A string holds a surrogate pair only where characters stop at #xFFFF, which SBCL's don't.")
 ("tests/source-diff.lisp"
  "(<= #xDC00 (char-code (char text (1+ index))) #xDFFF))"
  "A string holds a surrogate pair only where characters stop at #xFFFF, which SBCL's don't.")
 ("tests/git.lisp"
  "(when (and (<= #xD800 code #xDBFF) (< index (length string))"
  "A string holds a surrogate pair only where characters stop at #xFFFF, which SBCL's don't.")
 ("tests/git.lisp"
  "(<= #xDC00 (char-code (char string index)) #xDFFF))"
  "A string holds a surrogate pair only where characters stop at #xFFFF, which SBCL's don't."))

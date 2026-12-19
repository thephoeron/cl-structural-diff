;;;; tests/source.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The source front end: READ-SOURCE, READ-SOURCE-FILE, WRITE-SOURCE and
;;;; ROUND-TRIP-P.  The group SOURCE holds the reader to texts written by
;;;; hand.  The group SOURCE-FILES reads the files of this checkout, and two
;;;; files kept for the purpose under tests/fixtures/.  The group
;;;; SOURCE-PROPERTIES holds the reader to the source generator, which
;;;; doesn't use the library, and to CL:READ.

(in-package #:cl-structural-diff/tests)

;;; Helpers.

(defun read-quietly (text)
  "The tree READ-SOURCE reads from TEXT, and the reasons of the
DIFF-FALLBACK signals it gave, in order."
  (let ((reasons '()))
    (values (handler-bind ((diff-fallback (lambda (condition)
                                            (push (diff-fallback-reason condition) reasons))))
              (read-source text))
            (nreverse reasons))))

(defun forms (text)
  "The top-level forms READ-SOURCE reads from TEXT, as a list of nodes."
  (coerce (node-children (read-quietly text)) 'list))

(defun form (text)
  "The first top-level form READ-SOURCE reads from TEXT."
  (first (forms text)))

(defun outline (node)
  "NODE as a list (kind label child ...), with trivia and ranges left out."
  (list* (node-kind node) (node-label node) (map 'list #'outline (node-children node))))

(defun outlines (text)
  "The outline of each top-level form of TEXT."
  (mapcar #'outline (forms text)))

(defun nodes-in-order (node)
  "NODE and every node under it, in the order a reader meets them."
  (cons node (loop for child across (node-children node)
                   append (nodes-in-order child))))

(defun range-of (text &rest path)
  "The source range of the node at PATH, a list of child indexes, in the
tree READ-SOURCE reads from TEXT."
  (let ((node (read-quietly text)))
    (dolist (index path (node-source-range node))
      (setf node (aref (node-children node) index)))))

;;; ASDF is the build tool that loads these tests, not a dependency of
;;; theirs (D2 in notes/BUILD-PLAN.md).  It is asked where the checkout is because
;;; the truename of the file being compiled is the compiled file's on
;;; ABCL 1.9.2, as seen in CI on 2026-12-18.
(defparameter *checkout*
  (asdf:system-source-directory "cl-structural-diff")
  "The top of the checkout, where the system definition is.")

(defun checkout-file (name)
  "The pathname NAME, a string, under the top of the checkout."
  (merge-pathnames name *checkout*))

(defun checkout-sources ()
  "The files of Lisp source of the checkout: the system definition and the
.lisp files of src/ and tests/, with the fixtures left out."
  (append (directory (checkout-file "*.asd"))
          (loop for directory in '("src/" "tests/" "tests/harness/" "tests/generators/" "tests/tools/")
                append (directory (merge-pathnames "*.lisp" (checkout-file directory))))))

(defun all-true (&rest values)
  "True if every one of VALUES is true.  The tests use it in place of AND,
  which would leave a branch untaken whenever a check passes."
  (every (function identity) values))

(defun octets (&rest codes)
  "A vector of octets of CODES."
  (make-array (length codes) :element-type '(unsigned-byte 8) :initial-contents codes))

(defun decoding-error-offset (vector)
  "The offset SOURCE-ENCODING-ERROR gives when VECTOR, of octets, is
decoded, or NIL when there is no error."
  (handler-case (progn (decode-utf-8 vector) nil)
    (source-encoding-error (condition)
      (source-encoding-error-offset condition))))

(define-group source
  ;; The tree.
  (check "the root is :source and its children are the top-level forms"
         (let ((root (read-quietly "a (b) \"c\"")))
           (equal (list (node-kind root) (node-label root) (kinds-of (node-children root)))
                  '(:source nil (:symbol :list :string)))))
  (check "an empty text, and one of trivia alone, have no forms"
         (let ((empty (read-quietly ""))
               (blank (read-quietly (format nil "  ; nothing~%"))))
           (equal (list (length (node-children empty)) (node-trivia empty) (node-source-range empty)
                        (length (node-children blank)) (node-trivia blank))
                  (list 0 nil '(0 0 1 0 1 0)
                        0 (list :end (list '(:whitespace "  ") '(:comment "; nothing")
                                           (list :whitespace (string #\Newline))))))))
  (check "lists, dotted lists and vectors keep their elements in order"
         (equal (outlines "(a (b c)) (a . b) (a b . (c)) #(1 2) #3(x) ()")
                '((:list nil (:symbol "a") (:list nil (:symbol "b") (:symbol "c")))
                  (:dotted-list nil (:symbol "a") (:symbol "b"))
                  (:dotted-list nil (:symbol "a") (:symbol "b") (:list nil (:symbol "c")))
                  (:vector "#(" (:number "1") (:number "2"))
                  (:vector "#3(" (:symbol "x"))
                  (:list nil))))
  (check "a label is the text as written, so case and escapes are kept"
         (equal (outlines "FOO foo |Foo| f\\oo #:bar pkg:x pkg::y :k")
                '((:symbol "FOO") (:symbol "foo") (:symbol "|Foo|") (:symbol "f\\oo")
                  (:symbol "#:bar") (:symbol "pkg:x") (:symbol "pkg::y") (:symbol ":k"))))
  (check "the prefixes each have their kind, with the label as written"
         (equal (outlines "'a `b ,c ,@d ,.e #'f #.g #+h i #-j k #2A l #c m #S n #P o #1= p")
                '((:quote "'" (:symbol "a")) (:quasiquote "`" (:symbol "b"))
                  (:unquote "," (:symbol "c")) (:unquote-splicing ",@" (:symbol "d"))
                  (:unquote-splicing ",." (:symbol "e")) (:function "#'" (:symbol "f"))
                  (:read-eval "#." (:symbol "g"))
                  (:reader-conditional "#+" (:symbol "h") (:symbol "i"))
                  (:reader-conditional "#-" (:symbol "j") (:symbol "k"))
                  (:array "#2A" (:symbol "l")) (:complex "#c" (:symbol "m"))
                  (:structure "#S" (:symbol "n")) (:pathname "#P" (:symbol "o"))
                  (:label-definition "#1=" (:symbol "p")))))
  (check "strings, characters, bit vectors and label references are leaves"
         (equal (outlines "\"a \\\" b\" #\\a #\\Space #\\( #\\) #\\\\ #*1011 #* #12#")
                '((:string "\"a \\\" b\"") (:character "#\\a") (:character "#\\Space")
                  (:character "#\\(") (:character "#\\)") (:character "#\\\\")
                  (:bit-vector "#*1011") (:bit-vector "#*") (:label-reference "#12#"))))
  (check "number tokens follow the standard's syntax, at base 10"
         (equal (mapcar #'first
                        (outlines "1 -2 +3 1/2 -3/4 1. 1.5 .5 -.5 1e5 1.5d-3 +1.5F+2 6.02S23 7L0"))
                '(:number :number :number :number :number :number :number :number :number
                  :number :number :number :number :number)))
  (check "tokens that only look like numbers are symbols"
         (equal (mapcar #'first
                        (outlines "1+ - + -- 1/ /2 1/-2 1.2.3 e5 1e 1e+ .e5 1.e 1x \\1 |1| 1/2/3 1.5/2 +. -."))
                (make-list 20 :initial-element :symbol)))
  (check "#B, #O, #X and #nR read rationals in their radix, kept as written"
         (equal (outlines "#b101 #O17 #x1F #X-1f/2 #36rZZ #2r11")
                '((:number "#b101") (:number "#O17") (:number "#x1F") (:number "#X-1f/2")
                  (:number "#36rZZ") (:number "#2r11"))))
  (check "a number token keeps its text and is never reprinted"
         (equal (mapcar #'second (outlines "1.50 1.5d0 +007 #x0f 1/4 2/8"))
                '("1.50" "1.5d0" "+007" "#x0f" "1/4" "2/8")))
  (check "#+ and #- keep their feature expression and their form, whatever the features"
         (equal (outlines "#+(or sbcl ccl) (a) #-nothing-at-all b #+(and) c")
                '((:reader-conditional "#+" (:list nil (:symbol "or") (:symbol "sbcl") (:symbol "ccl"))
                   (:list nil (:symbol "a")))
                  (:reader-conditional "#-" (:symbol "nothing-at-all") (:symbol "b"))
                  (:reader-conditional "#+" (:list nil (:symbol "and")) (:symbol "c")))))
  (check "#. is read and never evaluated"
         (let ((*probe-evaluated* nil))
           (declare (special *probe-evaluated*))
           (all-true (equal (outline (form "#.(setf cl-structural-diff/tests::*probe-evaluated* t)"))
                       '(:read-eval "#." (:list nil (:symbol "setf")
                                         (:symbol "cl-structural-diff/tests::*probe-evaluated*")
                                         (:symbol "t"))))
                (null *probe-evaluated*))))
  (check "reading interns no symbol and makes no package"
         (let ((names '("CL-STRUCTURAL-DIFF-PROBE-ZQ1" "CL-STRUCTURAL-DIFF-PROBE-ZQ2"
                        "CL-STRUCTURAL-DIFF-PROBE-ZQ3")))
           (read-source "(cl-structural-diff-probe-zq1 :cl-structural-diff-probe-zq2
                           cl-structural-diff-probe-zq3::x #:cl-structural-diff-probe-zq1)")
           (all-true (notany (lambda (name)
                               (some (lambda (package) (find-symbol name package))
                                     '("CL-USER" "KEYWORD" "CL-STRUCTURAL-DIFF/TESTS"
                                       "CL-STRUCTURAL-DIFF/SOURCE")))
                             names)
                (eq nil (find-package "CL-STRUCTURAL-DIFF-PROBE-ZQ3")))))
  ;; Trivia.
  (check "trivia before a node is its :before, split into pieces"
         (equal (node-trivia (form (format nil " ; one~%#| two |#~Cx" #\Tab)))
                (list :before (list '(:whitespace " ") '(:comment "; one")
                                    (list :whitespace (string #\Newline))
                                    '(:block-comment "#| two |#")
                                    (list :whitespace (string #\Tab))))))
  (check "trivia before a closing parenthesis and before a dot belongs to the list"
         (equal (list (node-trivia (form "(a ; c
)")) (node-trivia (form "(a #|x|# . b)")))
                (list (list :end (list '(:whitespace " ") '(:comment "; c")
                                       (list :whitespace (string #\Newline))))
                      (list :dot '((:whitespace " ") (:block-comment "#|x|#") (:whitespace " "))))))
  (check "trivia after the last form belongs to the root"
         (equal (node-trivia (read-quietly "a ;; end"))
                '(:end ((:whitespace " ") (:comment ";; end")))))
  (check "block comments nest, and an unended one is not trivia"
         (multiple-value-bind (tree reasons) (read-quietly "#| a #| b |# c |# x #| open")
           (equal (list (outline tree) (node-trivia (aref (node-children tree) 0)) reasons)
                  '((:source nil (:symbol "x") (:opaque "#| open"))
                    (:before ((:block-comment "#| a #| b |# c |#") (:whitespace " ")))
                    (:unparseable)))))
  (check "a byte order mark at the start is trivia, and elsewhere it is not"
         (let ((mark (string-of-code-points #xFEFF)))
           (equal (list (node-trivia (form (format nil "~Ax" mark)))
                        (outlines (format nil "x ~Ay" mark)))
                  (list (list :before (list (list :byte-order-mark mark)))
                        (list (list :symbol "x") (list :symbol (format nil "~Ay" mark)))))))
  (check "the comments that open a file, with a blank line after them, are the root's"
         (flet ((split (text)
                  (let ((tree (read-quietly text)))
                    (list (getf (node-trivia tree) :before)
                          (getf (node-trivia (aref (node-children tree) 0)) :before)))))
           (equal (list (split (format nil ";;; a~%~%;; b~%(f)"))
                        (split (format nil ";;; a~%(f)"))
                        (split (format nil "~%~%(f)"))
                        (split (format nil "#|a|#~%~%~%(f)"))
                        (split (format nil ";;; a~%~%;;; b~%~%(f)")))
                  (list (list (list (list :comment ";;; a") (list :whitespace (format nil "~%~%")))
                              (list (list :comment ";; b") (list :whitespace (format nil "~%"))))
                        (list nil
                              (list (list :comment ";;; a") (list :whitespace (format nil "~%"))))
                        (list nil (list (list :whitespace (format nil "~%~%"))))
                        (list (list (list :block-comment "#|a|#")
                                    (list :whitespace (format nil "~%~%~%")))
                              nil)
                        (list (list (list :comment ";;; a") (list :whitespace (format nil "~%~%"))
                                    (list :comment ";;; b") (list :whitespace (format nil "~%~%")))
                              nil)))))
  (check "a blank line counts once for CR LF, and a lone CR counts"
         (flet ((opening (text)
                  (getf (node-trivia (read-quietly text)) :before)))
           (equal (mapcar (lambda (ends) (length (opening (concatenate (quote string) ";a" ends "(f)"))))
                          (list (coerce '(#\Return #\Linefeed) '(vector character))
                                (coerce '(#\Return #\Linefeed #\Return #\Linefeed) '(vector character))
                                (coerce '(#\Return #\Return) '(vector character))
                                (coerce '(#\Linefeed #\Return) '(vector character))))
                  '(0 2 2 2))))
  (check "nodes that differ only in trivia are equal, and trivia is plain data"
         (let ((a (read-quietly "(defun f (x) (* 2 x))"))
               (b (read-quietly (format nil "(defun f (x)   ; twice~%  (* 2~%     x))"))))
           (all-true (node-equal a b)
                (eq nil (equal (node-trivia (aref (node-children (aref (node-children b) 0)) 3))
                            (node-trivia (aref (node-children (aref (node-children a) 0)) 3))))
                (equal (node-trivia (aref (node-children (aref (node-children b) 0)) 3))
                       (list :before (list '(:whitespace "   ") '(:comment "; twice")
                                           (list :whitespace (format nil "~%  "))))))))
  ;; Source ranges.
  (check "a range is the offsets and the lines and columns of both ends"
         (equal (list (range-of "(a b)" 0) (range-of "(a b)" 0 1)
                      (range-of (format nil "x~%  (y~%z)") 1)
                      (range-of (format nil "x~%  (y~%z)") 1 1))
                '((0 5 1 0 1 5) (3 4 1 3 1 4) (4 9 2 2 3 2) (7 8 3 0 3 1))))
  (check "a range leaves out the :before trivia and holds the :end trivia"
         (equal (list (range-of "  'a" 0) (range-of "( a  )" 0) (range-of "#+ x  y" 0))
                '((2 4 1 2 1 4) (0 6 1 0 1 6) (0 7 1 0 1 7))))
  (check "lines end at LF, at CR LF and at CR alone"
         (let ((text (coerce (list #\a #\Linefeed #\b #\Return #\Linefeed #\c #\Return #\d)
                             '(vector character))))
           (equal (list (range-of text 0) (range-of text 1) (range-of text 2) (range-of text 3))
                  '((0 1 1 0 1 1) (2 3 2 0 2 1) (5 6 3 0 3 1) (7 8 4 0 4 1)))))
  (check "offsets and columns count code points, so a surrogate pair is one"
         (let ((text (concatenate '(vector character) "(" (string-of-code-points #x1D465 #x1D466) " y)")))
           (equal (list (range-of text 0 0) (range-of text 0 1) (range-of text 0))
                  '((1 3 1 1 1 3) (4 5 1 4 1 5) (0 6 1 0 1 6)))))
  (check "a surrogate pair held as two characters counts as one code point"
         (let ((text (string-of-codes #xD835 #xDC65 32 #x61)))
           (or (null text)
               (equal (range-of text 1) '(2 3 1 2 1 3)))))
  (check "the readers of a range take it apart, and reject what is not one"
         (let ((range '(4 10 2 2 3 2)))
           (all-true (equal (list (source-range-start range) (source-range-end range)
                             (source-range-start-line range) (source-range-start-column range)
                             (source-range-end-line range) (source-range-end-column range))
                       range)
                (every (lambda (reader)
                         (every (lambda (bad)
                                  (signals-p 'structural-diff-type-error
                                             (lambda () (funcall reader bad))))
                                '((1 2 3) (1 2 3 4 5 -6) (1 2 3 4 5 6 7) "range" (1 2 3 4 5 . 6))))
                       (list #'source-range-start #'source-range-end
                             #'source-range-start-line #'source-range-start-column
                             #'source-range-end-line #'source-range-end-column)))))
  ;; What can't be read.
  (check "an unknown reader macro in a list is opaque to the end of the list"
         (multiple-value-bind (tree reasons) (read-quietly "(a #?x (y \"z)\") w ) b")
           (equal (list (outline tree) (node-trivia (aref (node-children tree) 0)) reasons)
                  '((:source nil (:list nil (:symbol "a") (:opaque "#?x (y \"z)\") w"))
                     (:symbol "b"))
                    (:end ((:whitespace " ")))
                    (:unknown-reader-macro)))))
  (check "the scan for the end of a list skips strings, |...|, escapes, comments and #\\x"
         (equal (outlines (format nil "(a #?x \")\" |)| \\) ; )~% #| ) |# #\\) (b)) c"))
                (list (list :list nil '(:symbol "a")
                            (list :opaque (format nil "#?x \")\" |)| \\) ; )~% #| ) |# #\\) (b)")))
                      '(:symbol "c"))))
  (check "a form that can't be read at top level is opaque to the next line that starts with ("
         (multiple-value-bind (tree reasons)
             (read-quietly (format nil "(a~%) ) b (c~%  (d)~%(e)~%#{ x~%(f)"))
           (equal (list (outline tree) reasons)
                  (list (list :source nil '(:list nil (:symbol "a"))
                              (list :opaque (format nil ") b (c~%  (d)"))
                              '(:list nil (:symbol "e"))
                              '(:opaque "#{ x")
                              '(:list nil (:symbol "f")))
                        '(:unparseable :unknown-reader-macro)))))
  (check "text that ends inside a form is opaque from that form on"
         (equal (mapcar (lambda (text) (outlines text))
                        '("(a (b" "\"open" "a |open" "a |b\\" "a\\" "(a #?(" "#\\" "#" "#12" "'" ","
                          "(a . b" "(#?x \"open" "(#?x \"a\\" "(#?x |open" "(#?x |a\\" "(#?x ; no end"))
                '(((:opaque "(a (b")) ((:opaque "\"open")) ((:symbol "a") (:opaque "|open"))
                  ((:symbol "a") (:opaque "|b\\")) ((:opaque "a\\")) ((:opaque "(a #?("))
                  ((:opaque "#\\")) ((:opaque "#")) ((:opaque "#12")) ((:opaque "'")) ((:opaque ","))
                  ((:opaque "(a . b")) ((:opaque "(#?x \"open")) ((:opaque "(#?x \"a\\"))
                  ((:opaque "(#?x |open")) ((:opaque "(#?x |a\\")) ((:opaque "(#?x ; no end")))))
  (check "escapes inside |...| and strings are followed, in a token and in the scan"
         (equal (outlines "|a\\|b| (#?x \"a\\\"b)\") (#?y |c\\|d)|)")
                '((:symbol "|a\\|b|")
                  (:list nil (:opaque "#?x \"a\\\"b)\""))
                  (:list nil (:opaque "#?y |c\\|d)|")))))
  (check "what the standard calls an error is opaque and unparseable"
         (equal (mapcar (lambda (text) (nth-value 1 (read-quietly text)))
                        (list "(#<x>)" "(# )" "(#)" "(#3'x)" "(#=x)" "(##)" "(#r1)" "(#37r1)"
                              "(#*12)" "(#*\\1)" "(#x1G)" "(#: )" "(. a)" "(a . )" "(a . b c)"
                              "#(a . b)" "(...)" (format nil "(a~Cb)" (code-char 127))
                              "(')" "(#+x)" "(#b|1|)"))
                (make-list 21 :initial-element '(:unparseable))))
  (check "every other character after # is a reader macro the reader doesn't know"
         (equal (mapcar (lambda (text) (nth-value 1 (read-quietly text)))
                        '("(#!x)" "(#?x)" "(#[x])" "(#{x})" "(#d1)" "(#\"x\")" "(#@x)" "(#~x)" "(#6!x)"))
                (make-list 9 :initial-element '(:unknown-reader-macro))))
  (check "an opaque region signals diff-fallback from :common-lisp to :text"
         (let ((seen '()))
           (handler-bind ((diff-fallback (lambda (condition)
                                           (push (list (diff-fallback-from condition)
                                                       (diff-fallback-to condition)
                                                       (diff-fallback-reason condition))
                                                 seen))))
             (read-source "(#?x) #{y"))
           (equal (reverse seen)
                  '((:common-lisp :text :unknown-reader-macro)
                    (:common-lisp :text :unknown-reader-macro)))))
  ;; Writing back.
  (check "write-source gives the text back, to a string or to a stream"
         (let* ((text (format nil "~C; head~%(defun f (x) #| c |# 'x)  ~%#+x (a . b) #(1)~%" (code-char #xFEFF)))
                (tree (read-quietly text)))
           (all-true (string= (write-source tree) text)
                (eq nil (write-source tree (make-broadcast-stream)))
                (string= (with-output-to-string (out nil :element-type 'character) (write-source tree out)) text))))
  (check "write-source writes a node made of others, and refuses what isn't source"
         (let ((made (make-node :list :children (list (form "a") (form " b"))
                                      :trivia '(:end ((:whitespace " "))))))
           (all-true (string= (write-source made) "(a b )")
                (string= (write-source (form ";x
'y")) ";x
'y")
                (every (lambda (bad)
                         (signals-p 'structural-diff-type-error (lambda () (write-source bad))))
                       (list 'a (make-node :symbol :label 'a)
                             (make-node :symbol :label "a" :trivia '(:before ("x")))
                             (make-node :symbol :label "a" :trivia '(:before ((:whitespace))))
                             (make-node :symbol :label "a" :trivia '(:before ((:whitespace . " "))))
                             (make-node :symbol :label "a" :trivia '(:before ((:whitespace x)))))))))
  (check "round-trip-p is true of text that round-trips, opaque regions included"
         (every #'round-trip-p
                (list "" "a" (format nil "(a~% . b) ; c~%") "#?x (#{y) )" "\"open"
                      (string-of-code-points #x1D465 #x41))))
  (check "a round trip that differs gives NIL and the offset in code points"
         (equal (list (multiple-value-list (round-trip-difference "(a b)" "(a b)"))
                      (multiple-value-list (round-trip-difference "(a c)" "(a b)"))
                      (multiple-value-list (round-trip-difference "(a b)" "(a b) "))
                      (multiple-value-list (round-trip-difference "(a b)" "(a"))
                      (multiple-value-list
                       (round-trip-difference (string-of-code-points #x1D465 #x61)
                                              (string-of-code-points #x1D465 #x62))))
                '((t) (nil 3) (nil 5) (nil 2) (nil 1))))
  (check "the readers and round-trip-p take only strings"
         (every (lambda (function)
                  (signals-p 'structural-diff-type-error (lambda () (funcall function 'text))))
                (list #'read-source #'round-trip-p)))
  ;; With the rest of the library.
  (check "a diff of two source trees applies, and prints and reads back with its trivia"
         (let* ((a (read-quietly "(defun f (x) (* 2 x))"))
                (b (read-quietly (format nil "(defun f (x y)~%  ; sum~%  (+ x y))")))
                (script (diff a b))
                (back (sexp-to-script (read-from-string
                                       (with-standard-io-syntax
                                         (prin1-to-string (script-to-sexp script)))))))
           (all-true (node-equal (apply-edits a script) b)
                (node-equal (apply-edits a back) b)
                (equal (script-to-sexp back) (script-to-sexp script))))))

(define-group source-files
  (check "decode-utf-8 decodes every length of sequence, and a byte order mark"
         (string= (decode-utf-8 (octets #x41 #xCE #xBB #xE2 #x80 #xB2 #xEF #xBB #xBF
                                        #xF0 #x9D #x91 #xA5 #x7F))
                  (concatenate '(vector character) (string-of-code-points #x41 #x3BB #x2032 #xFEFF #x1D465)
                               (string-of-code-points #x7F))))
  (check "decode-utf-8 refuses what is not well-formed, at the octet that starts it"
         (equal (mapcar (lambda (codes) (decoding-error-offset (apply #'octets codes)))
                        '((#x41 #x80) (#x41 #xC0 #x80) (#xC1 #xBF) (#x41 #xC2) (#xC2 #x41)
                          (#xE0 #x9F #x80) (#xED #xA0 #x80) (#xE1 #x80) (#xF0 #x8F #x80 #x80)
                          (#xF4 #x90 #x80 #x80) (#xF5 #x80 #x80 #x80) (#xFF) (#x41 #xF0 #x9D #x91)))
                '(1 1 0 1 0 0 0 0 0 0 0 0 1)))
  (check "decode-utf-8 takes the ends of each range"
         (string= (decode-utf-8 (octets #xC2 #x80 #xDF #xBF #xE0 #xA0 #x80 #xED #x9F #xBF
                                        #xEE #x80 #x80 #xF0 #x90 #x80 #x80 #xF4 #x8F #xBF #xBD))
                  (string-of-code-points #x80 #x7FF #x800 #xD7FF #xE000 #x10000 #x10FFFD)))
  (check "read-source-file reads a UTF-8 file and gives its text too"
         (multiple-value-bind (tree text) (read-source-file (checkout-file "tests/fixtures/utf-8.lisp"))
           (let ((defun (aref (node-children tree) 0)))
             (all-true (string= (write-source tree) text)
                  (= (char-code (char text 0)) #xFEFF)
                  (equal (first (getf (node-trivia tree) :before))
                         (list :byte-order-mark (string-of-code-points #xFEFF)))
                  (eq nil (getf (node-trivia defun) :before))
                  (equal (outline (aref (node-children defun) 2))
                         (list :list nil (list :symbol (string-of-code-points #x1D465))))
                  (equal (node-source-range defun) '(125 163 4 0 6 10))
                  (equal (node-source-range (aref (node-children defun) 1)) '(132 133 4 7 4 8))))))
  (check "read-source-file signals source-encoding-error at the first octet that isn't UTF-8"
         (handler-case (progn (read-source-file (checkout-file "tests/fixtures/not-utf-8.lisp")) nil)
           (source-encoding-error (condition)
             (all-true (eql (source-encoding-error-offset condition) 78)
                  (typep condition 'structural-diff-error)
                  (search "78" (princ-to-string condition))))))
  (check "every file of source in the checkout round-trips"
         (let ((files (checkout-sources)))
           (all-true (> (length files) 30)
                (every (lambda (file)
                         (multiple-value-bind (tree text) (read-source-file file)
                           (string= (write-source tree) text)))
                       files))))
  (check-none "every file of source in the checkout reads with nothing opaque"
              (mapcar #'file-namestring
                      (remove-if-not (lambda (file)
                                       (find :opaque (nodes-in-order (read-quietly (nth-value 1 (read-source-file file))))
                                             :key #'node-kind))
                                     (checkout-sources)))))

;;; The properties.

(defun description-trivia (description)
  "The trivia the reader should give the node DESCRIPTION, from
RANDOM-SOURCE, describes."
  (destructuring-bind (before dot end) (nthcdr 3 description)
    (append (and before (list :before before))
            (and dot (list :dot dot))
            (and end (list :end end)))))

(defun node-as-data (node)
  "NODE and the nodes under it as a list: (kind label trivia child ...)."
  (list* (node-kind node) (node-label node) (node-trivia node)
         (map 'list #'node-as-data (node-children node))))

(defun description-as-data (description)
  "What NODE-AS-DATA gives for the node DESCRIPTION, from RANDOM-SOURCE,
describes."
  (list* (first description) (second description) (description-trivia description)
         (mapcar #'description-as-data (third description))))

(defun as-described-p (node description)
  "True if NODE is the node DESCRIPTION, from RANDOM-SOURCE, describes:
the same kind, label and trivia, and children as described one by one."
  (equal (node-as-data node) (description-as-data description)))

(defun lines-and-columns (text offsets)
  "For each of OFFSETS, offsets in code points into TEXT, a list of its
line and column, worked out here from the line ends of TEXT."
  (let ((line 1)
        (column 0)
        (offset 0)
        (index 0)
        (places (make-hash-table)))
    (flet ((note ()
             (setf (gethash offset places) (list line column))))
      (loop
        (note)
        (when (>= index (length text))
          (return))
        (let* ((char (char text index))
               (pair (and (< (1+ index) (length text))
                          (<= #xD800 (char-code char) #xDBFF)
                          (<= #xDC00 (char-code (char text (1+ index))) #xDFFF))))
          (cond ((or (char= char #\Linefeed)
                     (and (char= char #\Return)
                          (not (and (< (1+ index) (length text))
                                    (char= (char text (1+ index)) #\Linefeed)))))
                 (incf line)
                 (setf column 0))
                (t (incf column)))
          (incf index (if pair 2 1))
          (incf offset))))
    (mapcar (lambda (offset) (gethash offset places)) offsets)))

(defun relaid (description)
  "DESCRIPTION, from RANDOM-SOURCE, with its layout changed: every piece of
white space becomes one space, or one line feed after a line comment, and
every other piece of trivia is kept."
  (flet ((relay (pieces)
           (loop for piece in pieces
                 for previous = nil then last
                 for last = piece
                 collect (if (eq (first piece) :whitespace)
                             (list :whitespace (if (eq (first previous) :comment)
                                                   (string #\Linefeed)
                                                   " "))
                             piece))))
    (destructuring-bind (kind label children before dot end) description
      (list kind label (mapcar #'relaid children) (relay before) (relay dot) (relay end)))))

(defun node-shape (node)
  "The shape of NODE, read from standard syntax, as plain data, the same as
OBJECT-SHAPE gives for what CL:READ reads from the same text.  'x is the
list (quote x) to CL:READ, and #'x the list (function x)."
  (let ((label (node-label node))
        (children (map 'list #'node-shape (node-children node))))
    (case (node-kind node)
      (:list (cons :list children))
      (:vector (cons :vector children))
      (:symbol (list :symbol (string-upcase label)))
      (:number (list :number (read-from-string label)))
      (:string (list :string (read-from-string label)))
      (:quote (list* :list '(:symbol "QUOTE") children))
      (:function (list* :list '(:symbol "FUNCTION") children)))))

(defun object-shape (object)
  "The shape of OBJECT, a form CL:READ read, as plain data."
  (typecase object
    (list (cons :list (mapcar #'object-shape object)))
    (string (list :string object))
    (vector (cons :vector (map 'list #'object-shape object)))
    (symbol (list :symbol (symbol-name object)))
    (t (list :number object))))

(defun read-with-cl-read (text)
  "The forms CL:READ reads from TEXT, with standard syntax, nothing
evaluated, and symbols interned in a package of their own that is deleted
afterwards."
  (let ((package (make-package "CL-STRUCTURAL-DIFF/TESTS/SCRATCH" :use '())))
    (unwind-protect
         (with-standard-io-syntax
           (let ((*package* package)
                 (*read-eval* nil))
             (with-input-from-string (in text)
               (loop for form = (read in nil in)
                     until (eq form in)
                     collect form))))
      (delete-package package))))

(define-group source-properties
  (check "lines-and-columns counts a surrogate pair held as two characters as one"
         (let ((text (string-of-codes #xD835 #xDC65 10 #x61)))
           (or (null text)
               (equal (lines-and-columns text '(0 1 2 3)) '((1 0) (1 1) (2 0) (2 1))))))
  (check-trials "trials: generated text reads back as it was described"
      (rng size :count 400 :max-size 60)
    (let ((description (random-source rng size)))
      (as-described-p (read-quietly (source-text description)) description)))
  (check-trials "trials: every node's range is where the generator put it"
      (rng size :count 300 :max-size 60)
    (multiple-value-bind (text ranges) (source-text (random-source rng size))
      (let ((places (lines-and-columns text (loop for (start end) in ranges
                                                  append (list start end)))))
        (equal (mapcar #'node-source-range (nodes-in-order (read-quietly text)))
               (loop for (start end) in ranges
                     for (start-place end-place) on places by #'cddr
                     collect (append (list start end) start-place end-place))))))
  (check-trials "trials: generated text round-trips"
      (rng size :count 400 :max-size 60)
    (let ((text (source-text (random-source rng size))))
      (all-true (round-trip-p text)
           (string= (write-source (read-quietly text)) text))))
  (check-trials "trials: a change of layout alone gives an equal tree"
      (rng size :count 300 :max-size 60)
    (let ((description (random-source rng size)))
      (node-equal (read-quietly (source-text description))
                  (read-quietly (source-text (relaid description))))))
  (check-trials "trials: on standard syntax the tree has the shape CL:READ gives"
      (rng size :count 300 :max-size 60)
    (let* ((text (source-text (random-source rng size :standard t)))
           (forms (read-with-cl-read text))
           (nodes (coerce (node-children (read-quietly text)) 'list)))
      (equal (mapcar #'node-shape nodes) (mapcar #'object-shape forms)))))

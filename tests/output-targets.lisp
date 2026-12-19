;;;; tests/output-targets.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; The tests of the description of a diff that every output
;;;; target is made from, what each target shows of it at level 1, HTML
;;;; with CSS, and CHECK-OUTPUT-TARGETS.

(in-package #:cl-structural-diff/tests)

;;; Helpers.

(defun change-summary (change)
  "CHANGE as a list of its number, kind, group, level and places."
  (list (change-number change) (change-kind change) (change-group change) (change-level change)
        (change-base change) (change-target change)))

(defun parts-side (description side)
  "The text of the parts of DESCRIPTION on SIDE, :BASE or :TARGET."
  (with-output-to-string (out nil :element-type 'character)
    (dolist (part (description-parts description))
      (when (if (eq side :base) (part-base-start part) (part-target-start part))
        (write-string (part-text part) out)))))

(defun html-text (html side)
  "The text of SIDE, :BASE or :TARGET, in the HTML of an inline view made
with no context: what is in its pre elements, without the elements of
the other side, the tags and the links, and with the references
replaced by the characters they stand for."
  (let ((out (make-string-output-stream :element-type 'character))
        (stack '())
        (i 0)
        (inside nil)
        (n (length html)))
    (flet ((at (prefix)
             (and (<= (+ i (length prefix)) n) (string= prefix html :start2 i :end2 (+ i (length prefix))))))
      (loop while (< i n)
            do (cond ((at "<pre class=\"csd-text\">")
                      (setf inside t)
                      (incf i (length "<pre class=\"csd-text\">")))
                     ((at "</pre>") (setf inside nil) (incf i 6))
                     ((not inside) (incf i))
                     ((at "<del") (push :base stack) (setf i (1+ (position #\> html :start i))))
                     ((at "<ins") (push :target stack) (setf i (1+ (position #\> html :start i))))
                     ((or (at "</del>") (at "</ins>")) (pop stack) (incf i 6))
                     ((at "<a ") (setf i (+ (search "</a>" html :start2 i) 4)))
                     (t
                      (let ((char (char html i))
                            (next (1+ i)))
                        (when (char= char #\&)
                          (let* ((end (position #\; html :start i))
                                 (name (subseq html (1+ i) end)))
                            (setf next (1+ end)
                                  char (cond ((string= name "amp") #\&)
                                             ((string= name "lt") #\<)
                                             ((string= name "gt") #\>)
                                             ((string= name "quot") #\")
                                             ((string= name "#39") #\')
                                             (t (code-char (parse-integer name :start 2 :radix 16)))))))
                        (unless (member (if (eq side :base) :target :base) stack)
                          (write-char char out))
                        (setf i next))))))
    (get-output-stream-string out)))

(defparameter *void-elements* '("meta" "link"))

(defun well-formed-p (html)
  "True if HTML, as RENDER-HTML writes it, is well formed: every element is
closed in the order it was opened or written as a void element, every
attribute is quoted, and no < or & stands in text or in an attribute
except to start a tag or a reference."
  (let ((stack '())
        (i 0)
        (n (length html)))
    (loop while (< i n)
          do (let ((char (char html i)))
               (cond ((and (char= char #\<) (< (1+ i) n) (char= (char html (1+ i)) #\!))
                      ;; The doctype.
                      (unless (string= "<!DOCTYPE html>" html :start2 i :end2 (min n (+ i 15)))
                        (return-from well-formed-p nil))
                      (incf i 15))
                     ((char= char #\<)
                      (let* ((end (position #\> html :start i))
                             (closing (char= (char html (1+ i)) #\/))
                             (body (and end (subseq html (if closing (+ i 2) (1+ i)) end)))
                             (name (and body (subseq body 0 (position-if (lambda (c) (member c '(#\Space #\/))) body)))))
                        (unless (and end (plusp (length name)) (every #'alpha-char-p name)
                                     (not (find #\< body)))
                          (return-from well-formed-p nil))
                        ;; Attributes: name="value", with no < and every &
                        ;; starting a reference.
                        (let ((quotes (count #\" body)))
                          (unless (evenp quotes)
                            (return-from well-formed-p nil)))
                        (cond (closing
                               (unless (equal (pop stack) name)
                                 (return-from well-formed-p nil)))
                              ((member name *void-elements* :test #'string=)
                               (unless (char= (char body (1- (length body))) #\/)
                                 (return-from well-formed-p nil)))
                              (t (push name stack)))
                        (setf i (1+ end))))
                     ((char= char #\&)
                      (let ((end (position #\; html :start i)))
                        (unless (and end (< (- end i) 8)
                                     (every (lambda (c) (or (alphanumericp c) (char= c #\#)))
                                            (subseq html (1+ i) end)))
                          (return-from well-formed-p nil))
                        (setf i (1+ end))))
                     ((char= char #\>) (return-from well-formed-p nil))
                     (t (incf i)))))
    (null stack)))

(defun fixture-text (name)
  "The text of the file NAME of the checkout, read as UTF-8."
  (nth-value 1 (read-source-file (checkout-file name))))

;;; The description.

(define-group description
  (check "a description of source holds the definition, the level and the changes in reading order"
         (let* ((base (format nil "(defun a ())~%(defun b ())"))
                (target (format nil "(defun b ())~%(defun a ())~%(c)"))
                (description (describe-diff base (diff-source base target))))
           (equal (list (description-definition description) (description-level description)
                        (mapcar (lambda (change)
                                  (list (change-number change) (change-kind change) (change-group change)
                                        (change-level change) (change-base change) (change-target change)))
                                (description-changes description)))
                  '(:common-lisp 1
                    ((1 :move (:move 1) 1 ((13 25 2 0 2 12)) ((0 12 1 0 1 12)))
                     (2 :layout nil 1 nil ((12 13 1 12 2 0)))
                     (3 :layout nil 1 nil ((25 26 2 12 3 0)))
                     (4 :insert nil 1 nil ((26 29 3 0 3 3)))
                     (5 :layout nil 1 ((12 13 1 12 2 0)) nil))))))
  (check "the parts of a description give the base on one side and the target on the other"
         (let* ((base (format nil "(defun f (x)~%  ;; one~%  (* 2 x))"))
                (target (format nil "(defun f (y)~%  ;; two~%  (* x 2))"))
                (description (describe-diff base (diff-source base target))))
           (equal (list (parts-side description :base) (parts-side description :target))
                  (list base target))))
  (check "a part has its text, its marks with their changes, its change and where it starts"
         (let* ((description (describe-diff "(a)" (diff-source "(a)" "(b)")))
                (part (find-if #'part-marks (description-parts description))))
           (equal (list (part-text part) (mapcar #'car (part-marks part))
                        (change-number (part-change part))
                        (change-number (cdr (first (part-marks part))))
                        (part-base-start part) (part-target-start part))
                  '("a" (:delete) 1 1 1 nil))))
  (check "a description, its changes and its parts are of types of their own"
         (let ((description (describe-diff "(a)" (diff-source "(a)" "(b)"))))
           (all-true (typep description 'diff-description)
                     (every (lambda (change) (typep change 'change)) (description-changes description))
                     (every (lambda (part) (typep part 'part)) (description-parts description)))))
  (check "the record of a change is the provenance of its edit"
         (let* ((script (diff-source "(a)" "(b)"))
                (change (first (description-changes (describe-diff "(a)" script)))))
           (eq (change-record change) (edit-provenance (first (script-edits script))))))
  (check "a description of a tree that is not source lists its changes in the order of the script"
         (let* ((base (tree '(a b (c d))))
                (description (describe-diff base (diff base (tree '((c d) a x))))))
           (equal (list (description-definition description) (description-parts description)
                        (mapcar #'change-summary (description-changes description)))
                  '(nil nil
                    ((1 :move (:move 1) 1 (2) (:at () 0))
                     (2 :replace nil 1 (1) nil))))))
  (check "a wrap and an unwrap are one change each, with their moves in it"
         (let ((wrap (describe-diff (tree '(x a b y)) (diff (tree '(x a b y)) (tree '(x (a b) y)))))
               (unwrap (describe-diff (tree '(x (a b) y)) (diff (tree '(x (a b) y)) (tree '(x a b y))))))
           (equal (list (mapcar #'change-summary (description-changes wrap))
                        (mapcar #'change-summary (description-changes unwrap)))
                  '(((1 :wrap (:wrap 1) 1 nil (:at () 1)))
                    ((1 :unwrap (:unwrap 1) 1 (1) nil))))))
  (check "a wrap in the text holds, in the base, what it takes in, and an unwrap, in the target, what it lets go"
         (equal (list (mapcar #'change-summary
                              (description-changes (describe-diff "(x a b y)" (diff-source "(x a b y)" "(x (a b) y)"))))
                      (mapcar #'change-summary
                              (description-changes (describe-diff "(a (b c) d)" (diff-source "(a (b c) d)" "(a b c d)")))))
                '(((1 :layout nil 1 nil ((2 3 1 2 1 3)))
                   (2 :wrap (:wrap 1) 1 ((2 6 1 2 1 6)) ((3 8 1 3 1 8)))
                   (3 :layout nil 1 ((2 3 1 2 1 3)) nil))
                  ((1 :layout nil 1 ((2 3 1 2 1 3)) nil)
                   (2 :unwrap (:unwrap 1) 1 ((3 8 1 3 1 8)) ((2 6 1 2 1 6)))
                   (3 :layout nil 1 nil ((2 3 1 2 1 3)))))))
  (check "a wrap whose nodes can't be shown where they are is an insert and moves"
         (let* ((base (tree '(x a b y)))
                (description (describe-diff base (diff base (tree '(x (a b) z y))))))
           (equal (mapcar #'change-kind (description-changes description))
                  '(:insert :insert :move :move))))
  (check "an unwrap whose children land with something else is a delete and moves"
         (let ((base (tree '(x (a b) y))))
           (equal (mapcar #'change-kind
                          (description-changes
                           (describe-diff base (hand-script '(:delete (1) nil nil :unwrap)
                                                            '(:move (1 0) (:at () 1) nil :unwrap)
                                                            '(:move (1 1) (:at () 1) nil :unwrap)
                                                            '(:insert () (:at () 1) z)))))
                  '(:delete :move :move :insert))))
  (check "a script with no edits names the definition the base's kind suggests, at level 1"
         (equal (list (description-definition (describe-diff "(a)" '()))
                      (description-definition (describe-diff (tree '(a)) '()))
                      (description-level (describe-diff "(a)" '()))
                      (description-definition (describe-diff "(a)" (diff-source "(a)" "(a)"))))
                '(:common-lisp nil 1 :common-lisp)))
  (check "describe-diff checks its arguments"
         (equal (list (type-error-datum-of (lambda () (describe-diff 3 '())))
                      (type-error-datum-of (lambda () (describe-diff "(a)" :script)))
                      (edit-error-reason-of (lambda () (describe-diff (tree '(a)) (hand-script '(:delete (3) nil nil))))))
                '(3 :script :no-such-node)))
  (check-trials "trials: the parts of every description give both texts"
      (rng size :count 200 :max-size 30)
    (multiple-value-bind (a b) (pair-texts rng size)
      (let ((description (quietly #'describe-diff a (quietly #'diff-source a b))))
        (equal (list (parts-side description :base) (parts-side description :target))
               (list a b))))))

;;; The marker tree at level 1.

(define-group level-markers
  (check "the marker tree names the definition and the level at its head"
         (let ((source (render-markers "(a)" (diff-source "(a)" "(b)"))))
           (equal (list (subseq source 0 6) (printed (getf (rest source) :tree))
                        (subseq (render-markers (tree '(a)) (diff (tree '(a)) (tree '(b)))) 0 6))
                  '((:diff :definition :common-lisp :level 1 :tree) "(({a => b}))"
                    (:diff :definition nil :level 1 :tree)))))
  (check "a marker tree of source prints its tokens and forms as written, and interns no symbol"
         (let* ((base "(defun f (x) #(1 2) 'q #+sbcl x `(a ,b) (c . d) \"s\" #\\a)")
                (target "(defun f (y) #(1 3) 'r #+sbcl x `(a ,b) (c . e) \"t\" #\\b)")
                (printed (printed (marker-tree base (diff-source base target)))))
           (equal printed
                  "((defun f ({x => y}) #(1 {2 => 3}) '{q => r} #+sbcl x `(a ,b) (c . {d => e}) {\"s\" => \"t\"} {#\\a => #\\b}))")))
  (check "a source token and a source form keep their text"
         (let* ((tree (marker-tree "#(a) 'b" '()))
                (form (first tree))
                (quote (second tree)))
           (equal (list (typep form 'source-form) (typep (first (source-form-parts form)) 'source-token)
                        (source-form-prefix form) (mapcar #'source-token-text (source-form-parts form))
                        (source-form-suffix form) (source-form-prefix quote)
                        (source-token-text (first (source-form-parts quote))))
                  '(t t "#(" ("a") ")" "'" "b"))))
  (check "printed readably, a source token and a source form read back"
         (let* ((tree (marker-tree "#(a)" '()))
                (back (with-standard-io-syntax
                        (read-from-string (with-standard-io-syntax (prin1-to-string tree))))))
           (equal (list (source-form-prefix (first back))
                        (source-token-text (first (source-form-parts (first back)))))
                  '("#(" "a"))))
  (check "comments and layout show in the marker tree only when asked for"
         (let ((base (format nil "(f ; a~%  x)  (g   y)"))
               (target (format nil "(f ; b~%  x) (g y)")))
           (equal (list (printed (marker-tree base (diff-source base target)))
                        (printed (marker-tree base (diff-source base target) :trivia t)))
                  '("((f x) (g y))"
                    "((f {comment \"; a\" => \"; b\"} x) {layout (g {layout y})})"))))
  (check "a comment at the end of a list, and the comments that open a file, show as such"
         (let ((base (format nil ";; one~%~%(f x ; a~%)"))
               (target (format nil ";; two~%~%(f x ; b~%)")))
           (string= (printed (marker-tree base (diff-source base target) :trivia t))
                    "({comment \";; one\" => \";; two\"} (f x {comment \"; a\" => \"; b\"}))")))
  (check "a change of layout at the end of a list is a marker of its own"
         (string= (printed (marker-tree "(f x  )" (diff-source "(f x  )" "(f x)") :trivia t))
                  "((f x {layout}))"))
  (check "a moved node's comments show with it where it lands"
         (let ((base (format nil "(a)~%; c~%(b)"))
               (target (format nil "; d~%(b)~%(a)")))
           (string= (printed (marker-tree base (diff-source base target) :trivia t))
                    "({comment \"; c\" => \"; d\"} {>1 (b)} {layout (a)} {<1 (b)})")))
  (check "a wrap that can't be shown where its nodes are shows as an insert and moves"
         (equal (list (rendered '(x a b y) (diff (tree '(x a b y)) (tree '(x (a b) z y))))
                      (rendered '(p a b q) (hand-script '(:insert () (:at () 1) ())
                                                        '(:move (1) (:in 0 () 0) nil)
                                                        '(:move (2) (:in 0 () 0) nil)
                                                        '(:insert () (:at () 2) z))))
                '("(X {+ ({>1 A} {>2 B})} {+ Z} {<1 A} {<2 B} Y)"
                  "(P {+ ({>1 A} {>2 B})} {<1 A} {+ Z} {<2 B} Q)"))))

;;; The text view and the ranges at level 1.

(define-group level-text
  (check "the text view starts with a line that names the definition and the level and counts the changes"
         (equal (mapcar (lambda (pair)
                          (let ((text (render-source-diff (format nil (first pair))
                                                          (diff-source (format nil (first pair))
                                                                       (format nil (second pair)))
                                                          :context nil :layout (third pair))))
                            (subseq text 0 (position #\Newline text))))
                        '(("(a b)" "(a b)")
                          ("(a b c)" "(c b a x y)")
                          ("(a  b)" "(a b)")
                          ("(a  b)" "(a b)" t)
                          ("(f ; a~%)" "(f ; b~%)")
                          ("(a (b c))" "((b c) a)")))
                '("Compared as Common Lisp at level 1 (layout): no changes."
                  "Compared as Common Lisp at level 1 (layout): 2 replacements and 2 insertions."
                  "Compared as Common Lisp at level 1 (layout): no changes."
                  "Compared as Common Lisp at level 1 (layout): 1 change of layout."
                  "Compared as Common Lisp at level 1 (layout): 1 changed comment."
                  "Compared as Common Lisp at level 1 (layout): 1 move.")))
  (check "a wrap and an unwrap show as such, inline and side by side, plain and in colour"
         (equal (list (render-body "(x a b y)" (diff-source "(x a b y)" "(x (a b) y)") :context nil)
                      (escaped (render-body "(x a b y)" (diff-source "(x a b y)" "(x (a b) y)")
                                            :context nil :colour t))
                      (render-body "(a (b c) d)" (diff-source "(a (b c) d)" "(a b c d)") :context nil)
                      (render-body "(a (b c) d)" (diff-source "(a (b c) d)" "(a b c d)")
                                   :style :side-by-side :width 50 :context nil))
                (list "(x {&(&}a b{&)&} y)"
                      "(x <ESC>[35m(<ESC>[0ma b<ESC>[35m)<ESC>[0m y)"
                      "(a [&(&] b c[&)&] d)"
                      (lines "(a [&(&]b c[&)&] d)     | (a b c d)              "))))
  (check "the white space that ends a wrap or an unwrap is outside its mark"
         (let ((wrapped (format nil "(x (a b~%  ) y)")))
           (equal (list (render-body "(x a b y)" (diff-source "(x a b y)" wrapped) :context nil)
                        (render-body wrapped (diff-source wrapped "(x a b y)") :context nil))
                  (list (format nil "(x {&(&}a b~%  {&)&} y)")
                        (format nil "(x [&(&] a b~%  [&)&] y)")))))
  (check "the comments that open a file stay where they are when the first form moves"
         (let ((base (format nil ";;; The file.~%~%(defun a ())~%~%(defun b ())~%"))
               (target (format nil ";;; The file.~%~%(defun b ())~%~%(defun a ())~%")))
           (string= (render-body base (diff-source base target) :context nil)
                    (format nil ";;; The file.~%~%{>1 (defun b ())>}~%~%(defun a ())~%~%[<1 (defun b ())<]~%"))))
  (check "each range gives its group, its level and its record, and a second value names the definition and the level"
         (multiple-value-bind (changes head)
             (source-changes (format nil "(defun a ())~%(defun b ())")
                             (diff-source (format nil "(defun a ())~%(defun b ())")
                                          (format nil "(defun b ())~%(defun a ())~%(c)")))
           (equal (list (mapcar (lambda (change) (list (getf change :kind) (getf change :group)
                                                       (getf change :level)
                                                       (provenance-definition (getf change :record))))
                                changes)
                        head)
                  '(((:move (:move 1) 1 :common-lisp)
                     (:insert nil 1 :common-lisp))
                    (:definition :common-lisp :level 1)))))
  (check "the ranges of a wrap and an unwrap give what they hold on the other side"
         (equal (list (listed-changes "(x a b y)" (diff-source "(x a b y)" "(x (a b) y)"))
                      (listed-changes "(a (b c) d)" (diff-source "(a (b c) d)" "(a b c d)")))
                '(((:kind :wrap :base (2 6 1 2 1 6) :target (3 8 1 3 1 8) :group (:wrap 1) :level 1))
                  ((:kind :unwrap :base (3 8 1 3 1 8) :target (2 6 1 2 1 6) :group (:unwrap 1) :level 1))))))

;;; HTML.

(define-group html
  (check "a page has a doctype, a title, the stylesheet and the diff"
         (let ((page (render-html "(a)" (diff-source "(a)" "(b)") :title "a < b")))
           (all-true (starts-with-p (format nil "<!DOCTYPE html>~%<html lang=\"en\">~%<head>~%<meta charset=\"utf-8\"/>~%<title>a &lt; b</title>~%<style>~%") page)
                     (search (html-stylesheet) page)
                     (search "<div class=\"csd-diff csd-inline\" data-definition=\"common-lisp\" data-level=\"1\">" page)
                     (search (format nil "</div>~%</body>~%</html>~%") page)
                     (well-formed-p page))))
  (check "a page links a stylesheet given by name, or has none"
         (let ((linked (render-html "(a)" '() :stylesheet "x.css?a=1&b=\"2\""))
               (none (render-html "(a)" '() :stylesheet nil)))
           (all-true (search "<link rel=\"stylesheet\" href=\"x.css?a=1&amp;b=&quot;2&quot;\"/>" linked)
                     (eq nil (search "<style>" linked))
                     (eq nil (search "<style>" none))
                     (eq nil (search "<link" none))
                     (well-formed-p linked)
                     (well-formed-p none))))
  (check "a fragment is the div alone, with its head"
         (string= (render-html "(a)" (diff-source "(a)" "(b)") :page nil :context nil)
                  (lines "<div class=\"csd-diff csd-inline\" data-definition=\"common-lisp\" data-level=\"1\">"
                         "<p class=\"csd-head\">Compared as Common Lisp at level 1 (layout): 1 replacement.</p>"
                         (concatenate '(vector character)
                                      "<div class=\"csd-hunk\"><pre class=\"csd-text\">("
                                      "<del class=\"csd-change csd-delete csd-kind-replace\" id=\"csd-c1\" data-change=\"1\" data-kind=\"replace\" data-level=\"1\" data-definition=\"common-lisp\">a</del>"
                                      "<ins class=\"csd-change csd-insert csd-kind-replace\" data-change=\"1\" data-kind=\"replace\" data-level=\"1\" data-definition=\"common-lisp\">b</ins>"
                                      ")</pre></div>")
                         "</div>")))
  (check "the two ends of a move link to each other, and each change's first element has an id"
         (let ((html (render-html "(a (b))" (diff-source "(a (b))" "((b) a)") :page nil :id-prefix "d1")))
           (all-true (search "id=\"d1-c1-to\"" html)
                     (search "id=\"d1-c1-from\"" html)
                     (search "<a class=\"csd-link\" href=\"#d1-c1-from\" data-label=\"1\"></a>" html)
                     (search "<a class=\"csd-link\" href=\"#d1-c1-to\" data-label=\"1\"></a>" html)
                     (search "data-group=\"move-1\"" html))))
  (check "a fallback is named on the elements of its change"
         (let* ((base "(f (a b c d e))")
                (html (quietly #'render-html base (quietly #'diff-source base "(f (v w x y z))" :budget 0)
                               :page nil)))
           (integerp (search "data-fallback=\"over-budget\"" html))))
  (check "compared text is escaped, control characters and carriage returns too"
         (let* ((base (format nil "(f \"<script>alert('x')</script> & ~C~C~C\")"
                              (code-char 1) (code-char 127) #\Return))
                (target "(f \"&lt;\")")
                (html (render-html base (diff-source base target) :page nil :context nil)))
           (all-true (search "&quot;&lt;script&gt;alert(&#39;x&#39;)&lt;/script&gt; &amp; &#x1;&#x7F;&#xD;&quot;" html)
                     (search "&quot;&amp;lt;&quot;" html)
                     (eq nil (search "<script" html))
                     (well-formed-p html)
                     (equal (list (html-text html :base) (html-text html :target)) (list base target)))))
  (check "side by side, a table has a row for each line of each side, without its line end"
         (let ((html (render-html (format nil "(a~% b)") (diff-source (format nil "(a~% b)") (format nil "(a~% c)"))
                                  :page nil :style :side-by-side :context 0))
               (whole (render-html (format nil "(a~% b)") (diff-source (format nil "(a~% b)") (format nil "(a~% c)"))
                                   :page nil :style :side-by-side :context nil)))
           (all-true (search "<tr><td class=\"csd-base\">(a</td><td class=\"csd-target\">(a</td></tr>" whole)
                     (search "<table class=\"csd-side-by-side\">" html)
                     (search "<tr class=\"csd-hunk-head\"><td colspan=\"2\">@@ -2 +2 @@</td></tr>" html)
                     (search (concatenate '(vector character) "<tr><td class=\"csd-base\"> "
                                          "<del class=\"csd-change csd-delete csd-kind-replace\" id=\"csd-c1\"")
                             html)
                     (well-formed-p html))))
  (check "with layout, a change of white space is an element of its own kind, and without, it is not there"
         (let ((shown (render-html "(a  b)" (diff-source "(a  b)" "(a b)") :page nil :layout t))
               (hidden (render-html "(a  b)" (diff-source "(a  b)" "(a b)") :page nil)))
           (all-true (search "<del class=\"csd-change csd-layout csd-kind-layout\"" shown)
                     (search "<ins class=\"csd-change csd-layout csd-kind-layout\"" shown)
                     (eq nil (search "csd-change" hidden)))))
  (check "the HTML of the fixture is the same on every implementation"
         (same-text-p (render-html (fixture-text "tests/fixtures/git-old.lisp")
                                    (diff-source (fixture-text "tests/fixtures/git-old.lisp")
                                                 (fixture-text "tests/fixtures/git-new.lisp"))
                                    :title "git-old.lisp and git-new.lisp")
                       (fixture-text "tests/fixtures/html-expected.html")))
  (check "to a stream, it writes the HTML and returns nil"
         (let* ((value :none)
                (text (with-output-to-string (out nil :element-type 'character)
                        (setf value (render-html "(a)" '() :stream out :page nil)))))
           (equal (list (starts-with-p "<div class=\"csd-diff csd-inline\"" text) value) '(t nil))))
  (check "render-html checks its arguments"
         (equal (list (type-error-datum-of (lambda () (render-html "a" '() :style :wide)))
                      (type-error-datum-of (lambda () (render-html "a" '() :context -1)))
                      (type-error-datum-of (lambda () (render-html "a" '() :page 1)))
                      (type-error-datum-of (lambda () (render-html "a" '() :stylesheet 1)))
                      (type-error-datum-of (lambda () (render-html "a" '() :title 'x)))
                      (type-error-datum-of (lambda () (render-html "a" '() :id-prefix nil)))
                      (typep (type-error-datum-of (lambda () (render-html (tree '(a)) '()))) 'node))
                (list :wide -1 1 1 'x nil t)))
  (check "the stylesheet is ASCII, and write-stylesheet writes it to a file"
         (let ((file (scratch-file "csd.css")))
           (all-true (every (lambda (char) (< (char-code char) 128)) (html-stylesheet))
                     (search ".csd-delete" (html-stylesheet))
                     (eq (write-stylesheet file) file)
                     (eq (write-stylesheet file) file)
                     (same-text-p (fixture-text-of file) (html-stylesheet))))))

(defun fixture-text-of (pathname)
  "The text of the file PATHNAME, read as UTF-8."
  (nth-value 1 (read-source-file pathname)))

(define-group html-properties
  (check-trials "trials: the HTML is well formed and gives back both texts"
      (rng size :count 200 :max-size 30)
    (multiple-value-bind (a b) (pair-texts rng size)
      (let* ((script (quietly #'diff-source a b))
             (inline (quietly #'render-html a script :context nil :layout t))
             (side (quietly #'render-html a script :style :side-by-side :page nil)))
        (all-true (well-formed-p inline)
                  (well-formed-p side)
                  (equal (list (html-text inline :base) (html-text inline :target)) (list a b))))))
  (check "the test of well formed HTML tells it from what is not"
         (equal (mapcar #'well-formed-p
                        (list "<p>a</p>" "<p>a" "<p><b>a</p></b>" "<p>a < b</p>" "<p>a & b</p>"
                              "<p x=\"1>a</p>" "<meta charset=\"x\">" "<meta charset=\"x\"/>" "a > b"
                              "<!DOCTYPE html><p>&amp;</p>" "<!DOCTYPE htm>" "<p <b>a</p>"))
                '(t nil nil nil nil nil nil t nil t nil nil))))

;;; The check of every output target.

(define-group output-target-checks
  (check "every output target of the fixture shows what its description says"
         (let ((old (fixture-text "tests/fixtures/git-old.lisp"))
               (new (fixture-text "tests/fixtures/git-new.lisp")))
           (equal (list (check-output-targets old (diff-source old new))
                        (check-output-targets old (diff-source old new) :layout t))
                  '(nil nil))))
  (check "a change of layout alone shows on no target unless it is asked for, and as layout when it is"
         (equal (list (check-output-targets "(a  b)" (diff-source "(a  b)" "(a b)"))
                      (check-output-targets "(a  b)" (diff-source "(a  b)" "(a b)") :layout t)
                      (mapcar (lambda (change) (getf change :kind))
                              (source-changes "(a  b)" (diff-source "(a  b)" "(a b)") :layout t)))
                '(nil nil (:layout))))
  (check "check-output-targets checks its arguments"
         (equal (list (typep (type-error-datum-of (lambda () (check-output-targets (tree '(a)) '()))) 'node)
                      (edit-error-reason-of (lambda () (check-output-targets "(a)" (hand-script '(:delete (3) nil nil))))))
                '(t :no-such-node)))
  (check-trials "trials: every output target shows every diff of random texts as its description says"
      (rng size :count 150 :max-size 30)
    (multiple-value-bind (a b) (pair-texts rng size)
      (let ((script (quietly #'diff-source a b)))
        (equal (list (quietly #'check-output-targets a script)
                     (quietly #'check-output-targets a script :layout t))
               '(nil nil))))))

(defun trivia-script (&rest edits)
  "An edit script of :TRIVIA edits, each (path trivia), with no provenance."
  (sexp-to-script (list :edit-script
                        (mapcar (lambda (edit)
                                  (list :trivia (first edit) nil (second edit) nil
                                        '(:provenance nil :node 1 nil)))
                                edits)
                        '())))

(defun hand-kinds (base &rest edits)
  "The kinds of the changes of the description of the hand script EDITS on
the object BASE."
  (mapcar #'change-kind (description-changes (describe-diff (tree base) (apply #'hand-script edits)))))

(define-group level-details
  (check "a definition and a level are named as given: a keyword, a string, a symbol or none"
         (flet ((head (definition &optional (level 1))
                  (let ((text (render-source-diff "(a)" (diff-source "(a)" "(b)" :definition definition
                                                                                 :level level))))
                    (subseq text 0 (position #\Newline text)))))
           (equal (list (head :common-lisp) (head "Scheme") (head 'my-lisp) (head 42) (head nil)
                        (head :common-lisp :probe-kind))
                  '("Compared as Common Lisp at level 1 (layout): 1 replacement."
                    "Compared as Scheme at level 1 (layout): 1 replacement."
                    "Compared as My Lisp at level 1 (layout): 1 replacement."
                    "Compared as 42 at level 1 (layout): 1 replacement."
                    "Compared at level 1 (layout): 1 replacement."
                    "Compared as Common Lisp at level PROBE-KIND: no changes."))))
  (check "with no definition, HTML names none, and the targets still agree"
         (let ((script (diff-source "(a)" "(b)" :definition nil)))
           (equal (list (search "data-definition" (render-html "(a)" script))
                        (check-output-targets "(a)" script))
                  '(nil nil))))
  (check "a change of trivia in a tree that is not source is a comment or layout"
         (equal (mapcar #'change-kind
                        (description-changes
                         (describe-diff (tree '(a b))
                                        (trivia-script '((0) (:before ((:comment ";x"))))
                                                       '((1) (:before ((:whitespace "  "))))))))
                '(:comment :layout)))
  (check "side by side, with layout, the white space before a deleted form is layout of the base"
         (search (concatenate '(vector character) "<td class=\"csd-base\">(a<del class=\"csd-change csd-layout csd-kind-layout\" id=\"csd-c1\""
                              " data-change=\"1\" data-kind=\"layout\" data-level=\"1\" data-definition=\"common-lisp\"> </del>")
                 (render-html "(a b c)" (diff-source "(a b c)" "(a c)") :page nil :style :side-by-side
                                                                          :layout t :context nil)))
  (check "a wrap or an unwrap inside a moved form shows as such where the form lands and where it leaves"
         (equal (list (render-body "(defun h ())(defun f () (g (a b)))(defun k ())"
                                   (diff-source "(defun h ())(defun f () (g (a b)))(defun k ())"
                                                "(defun f () (g a b))(defun h ())(defun k ())")
                                   :context nil)
                      (render-body "(defun h ())(defun f () (g a b))(defun k ())"
                                   (diff-source "(defun h ())(defun f () (g a b))(defun k ())"
                                                "(defun f () (g (a b)))(defun h ())(defun k ())")
                                   :context nil))
                '("{>1 (defun f () (g a b))>}(defun h ())[<1 (defun f () (g [&(&]a b[&)&]))<](defun k ())"
                  "{>1 (defun f () (g {&(&}a b{&)&}))>}(defun h ())[<1 (defun f () (g a b))<](defun k ())")))
  (check "a wrap shows as such only when its nodes sit together where it lands, with nothing kept between"
         (equal (list (hand-kinds '(p a b q) '(:insert () (:at () 3) () :wrap)
                                  '(:move (1) (:in 0 () 0) nil :wrap) '(:move (2) (:in 0 () 0) nil :wrap))
                      (hand-kinds '(p a b x q) '(:insert () (:at () 4) () :wrap)
                                  '(:move (1) (:in 0 () 0) nil :wrap) '(:move (2) (:in 0 () 0) nil :wrap)
                                  '(:delete (3) nil nil))
                      (hand-kinds '(p a b x q) '(:insert () (:at () 4) () :wrap)
                                  '(:move (1) (:in 0 () 0) nil :wrap) '(:move (2) (:in 0 () 0) nil :wrap))
                      (hand-kinds '(p a b q) '(:insert () (:at () 1) () :wrap))
                      (hand-kinds '(p a b q) '(:insert () (:at () 1) (z) :wrap)
                                  '(:move (1) (:in 0 () 0) nil :wrap) '(:move (2) (:in 0 () 0) nil :wrap))
                      (hand-kinds '(p a b q) '(:insert () (:at () 1) () :wrap)
                                  '(:move (1) (:in 0 () 0) nil :wrap) '(:move (3) (:in 0 () 0) nil :wrap))
                      (hand-kinds '(p (a b) q) '(:insert () (:at () 1) () :wrap)
                                  '(:move (1 0) (:in 0 () 0) nil :wrap) '(:move (1 1) (:in 0 () 0) nil :wrap)))
                '((:wrap) (:wrap :delete) (:insert :move :move) (:insert) (:insert :move :move)
                  (:insert :move :move) (:insert :move :move))))
  (check "an unwrap shows as such only when its children land together beside it, with nothing kept between"
         (equal (list (hand-kinds '(x (a . b) y) '(:delete (1) nil nil :unwrap)
                                  '(:move (1 0) (:at () 1) nil :unwrap) '(:move (1 1) (:at () 1) nil :unwrap))
                      (hand-kinds '(x (a b) y) '(:insert () (:at () 0) (k)) '(:delete (1) nil nil :unwrap)
                                  '(:move (1 0) (:in 0 () 1) nil :unwrap) '(:move (1 1) (:in 0 () 1) nil :unwrap))
                      (hand-kinds '((x) (a b)) '(:delete (1) nil nil :unwrap)
                                  '(:move (1 0) (:at (0) 1) nil :unwrap) '(:move (1 1) (:at (0) 1) nil :unwrap))
                      (hand-kinds '(p (a b) x q) '(:delete (1) nil nil :unwrap) '(:delete (2) nil nil)
                                  '(:move (1 0) (:at () 3) nil :unwrap) '(:move (1 1) (:at () 3) nil :unwrap))
                      (hand-kinds '(p (a b) x q) '(:delete (1) nil nil :unwrap)
                                  '(:move (1 0) (:at () 3) nil :unwrap) '(:move (1 1) (:at () 3) nil :unwrap)))
                '((:delete :move :move) (:insert :delete :move :move) (:delete :move :move)
                  (:unwrap :delete) (:delete :move :move)))))

(define-group output-target-failures
  (check "check-output-targets reports targets that don't name the definition and the level or miss a change"
         (equal (check-output-targets "(a b)" (diff-source "(a b)" "(a c)")
                                      :markers (lambda (base script &key trivia)
                                                 (declare (ignore base script trivia))
                                                 (list :diff :definition nil :level 2 :tree nil))
                                      :text (lambda (&rest arguments)
                                              (declare (ignore arguments))
                                              (format nil "No head.~%(a b)"))
                                      :ranges (lambda (&rest arguments)
                                                (declare (ignore arguments))
                                                (values '() '(:definition nil :level 1)))
                                      :html (lambda (&rest arguments)
                                              (declare (ignore arguments))
                                              ""))
                '((:target :marker-tree :change nil :problem :head)
                  (:target :text :change nil :problem :head)
                  (:target :ranges :change nil :problem :head)
                  (:target :html :change nil :problem :head)
                  (:target :marker-tree :change 1 :problem :missing)
                  (:target :ranges :change 1 :problem :missing)
                  (:target :html :change 1 :problem :missing)
                  (:target :text :change 1 :problem :missing)
                  (:target :html :change 1 :problem :missing)
                  (:target :text :change 1 :problem :missing))))
  (check "check-output-targets reports an element of HTML that is no change of the description"
         (equal (check-output-targets "(a b)" (diff-source "(a b)" "(a c)")
                                      :html (lambda (&rest arguments)
                                              (concatenate '(vector character) (apply #'render-html arguments)
                                                           "<ins class=\"csd-change csd-insert csd-kind-insert\" data-change=\"9\">x</ins>")))
                '((:target :html :change nil :problem :extra))))
  (check "check-output-targets reports layout shown when it was not asked for, on each target"
         (equal (check-output-targets "(a  b)" (diff-source "(a  b)" "(a b)")
                                      :markers (lambda (base script &rest keys)
                                                 (apply #'render-markers base script :trivia t keys))
                                      :text (lambda (base script &rest keys)
                                              (apply #'render-source-diff base script :layout t keys))
                                      :ranges (lambda (base script &rest keys)
                                                (apply #'source-changes base script :layout t keys))
                                      :html (lambda (base script &rest keys)
                                              (apply #'render-html base script :layout t keys)))
                '((:target :text :change nil :problem :head)
                  (:target :html :change nil :problem :head)
                  (:target :html :change nil :problem :extra)
                  (:target :text :change nil :problem :layout-shown)
                  (:target :html :change nil :problem :layout-shown)
                  (:target :ranges :change nil :problem :layout-shown)
                  (:target :marker-tree :change nil :problem :layout-shown)))))

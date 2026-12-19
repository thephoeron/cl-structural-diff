;;;; src/html.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; HTML with CSS, made from the description of a diff of source
;;;; (src/description.lisp):
;;;;
;;;;   RENDER-HTML       a whole page or a fragment, inline or side by side
;;;;   HTML-STYLESHEET   the default stylesheet, as a string
;;;;   WRITE-STYLESHEET  the default stylesheet, written to a file
;;;;
;;;; Every change is an element, del for text of the base and ins for text
;;;; of the target, with classes for its mark and for the kind of its
;;;; change, and data attributes for its change's number, kind, level and
;;;; record.  The two ends of a move link to each other.  Every character
;;;; of compared text is escaped, so nothing in a compared file can act as
;;;; markup or script in the page, and the page has no script of its own.
;;;; The class names, all starting with csd-, are part of the API: see
;;;; docs/html.md.

(in-package #:cl-structural-diff/rendering)

;;; Escaping.

(defun write-escaped (string stream)
  "Write STRING to STREAM as HTML text or the value of an attribute: &, <,
>, \" and ' as character references, and so is every control character
but tab and line feed, a carriage return included, so that the page
keeps it."
  (loop for char across string
        for code = (char-code char)
        do (case char
             (#\& (write-string "&amp;" stream))
             (#\< (write-string "&lt;" stream))
             (#\> (write-string "&gt;" stream))
             (#\" (write-string "&quot;" stream))
             (#\' (write-string "&#39;" stream))
             (t (if (or (and (< code 32) (/= code 9) (/= code 10))
                        (<= 127 code 159))
                    (format stream "&#x~X;" code)
                    (write-char char stream))))))

(defun attribute-text (value)
  "VALUE as the text of an attribute: a symbol's name in lower case."
  (if (symbolp value)
      (string-downcase (symbol-name value))
      (princ-to-string value)))

;;; The marks of a part, as HTML shows them.

(defun html-marks (part layout)
  "The marks of PART that HTML shows, innermost first, each a pair (kind
. change), or :HIDDEN when the text is not shown at all.  As in the text
view, layout is left unmarked, and the old layout hidden, unless LAYOUT
is true; then it is marked as :LAYOUT-OLD or :LAYOUT-NEW.  Layout inside
a mark of its own side is plain text of that mark."
  (let ((shown '()))
    (loop for (mark . outer) on (part-marks part)
          do (flet ((inside (test)
                      (some (lambda (mark) (funcall test (car mark))) outer)))
               (case (car mark)
                 (:layout-old (cond ((inside #'base-only-p))
                                    (layout (push mark shown))
                                    (t (return-from html-marks :hidden))))
                 (:space-old (when (and layout (not (inside #'base-only-p)))
                               (push (cons :layout-old (cdr mark)) shown)))
                 (:layout-new (when (and layout (not (inside #'target-only-p)))
                                (push mark shown)))
                 (t (push mark shown)))))
    (nreverse shown)))

(defun html-side-marks (marks side layout)
  "The marks of MARKS that the SIDE, :BASE or :TARGET, of the side-by-side
view shows: the layout of that side only when LAYOUT is true."
  (let ((own (if (eq side :base) '(:layout-old :space-old) '(:layout-new))))
    (loop for mark in marks
          unless (and (member (car mark) own) (not layout))
            collect (if (eq (car mark) :space-old) (cons :layout-old (cdr mark)) mark))))

;;; Elements.

(defvar *opened* nil
  "A table of the changes and ends of moves whose first element has been
written, so that only it carries the id.")

(defvar *prefix* "csd"
  "The prefix of the ids of the page being written.")

(defun mark-id (change kind)
  "The id of the first element of CHANGE in the mark KIND."
  (format nil "~A-c~D~@[-~A~]" *prefix* (change-number change)
          (case kind (:move-from "from") (:move-to "to"))))

(defun open-element (mark stream)
  "Write the start tag of the element of MARK, a pair (kind . change), or
of a part of a conflict."
  (when (member (car mark) '(:conflict-kept :conflict-ours :conflict-theirs :conflict-label))
    (return-from open-element (open-conflict-element mark stream)))
  (destructuring-bind (kind . change) mark
    (let* ((record (change-record change))
           ;; The first element of each change carries its id; each end
           ;; of a move has its own.
           (key (if (member kind '(:move-from :move-to)) (cons change kind) change))
           (first (not (gethash key *opened*))))
      (setf (gethash key *opened*) t)
      (format stream "<~A class=\"csd-change csd-~A csd-kind-~A\""
              (if (base-only-p kind) "del" "ins")
              (if (member kind '(:layout-old :layout-new)) "layout" (attribute-text kind))
              (attribute-text (change-kind change)))
      (when first
        (write-string " id=\"" stream)
        (write-escaped (mark-id change kind) stream)
        (write-string "\"" stream))
      (format stream " data-change=\"~D\" data-kind=\"~A\" data-level=\"~A\""
              (change-number change) (attribute-text (change-kind change))
              (attribute-text (change-level change)))
      (when (change-group change)
        (format stream " data-group=\"~A-~D\"" (attribute-text (first (change-group change)))
                (second (change-group change))))
      (when (provenance-definition record)
        (write-string " data-definition=\"" stream)
        (write-escaped (attribute-text (provenance-definition record)) stream)
        (write-string "\"" stream))
      (when (provenance-fallback record)
        (format stream " data-fallback=\"~A\"" (attribute-text (provenance-fallback record))))
      (when (change-side change)
        (format stream " data-side=\"~A\"" (attribute-text (change-side change))))
      (write-string ">" stream)
      ;; Each end of a move starts with a link to the other.
      (when (and first (member kind '(:move-from :move-to)))
        (write-string "<a class=\"csd-link\" href=\"#" stream)
        (write-escaped (mark-id change (if (eq kind :move-from) :move-to :move-from)) stream)
        (format stream "\" data-label=\"~D\"></a>" (second (change-group change)))))))

(defun close-element (mark stream)
  (format stream "</~A>" (cond ((eq (car mark) :conflict-label) "a")
                               ((member (car mark) '(:conflict-kept :conflict-ours :conflict-theirs))
                                "span")
                               ((base-only-p (car mark)) "del")
                               (t "ins"))))

(defun conflict-id (region part)
  "The id of PART, :KEPT, :OURS or :THEIRS, of the conflict REGION."
  (format nil "~A-x~D-~A" *prefix* (conflict-region-number region) (attribute-text part)))

(defun open-conflict-element (mark stream)
  "Write the start tag of the element of MARK, a part of a conflict in the
view of a merge: (:conflict-kept . region), (:conflict-ours . region) or
(:conflict-theirs . region) around a part's text, and (:conflict-label
. (region . part)) for the line that heads a part, a link to the next
part."
  (destructuring-bind (kind . what) mark
    (if (eq kind :conflict-label)
        (destructuring-bind (region . part) what
          (write-string "<a class=\"csd-conflict-label\" href=\"#" stream)
          (write-escaped (conflict-id region (ecase part
                                               (:kept :ours)
                                               (:ours :theirs)
                                               ((:theirs :end) :kept)))
                         stream)
          (format stream "\" data-conflict=\"~D\">" (conflict-region-number region)))
        ;; The pieces of one part of a conflict come together, and are
        ;; all in one hunk, as every line of a conflict is changed, so the
        ;; span of a part opens once and takes its id.
        (let ((part (ecase kind (:conflict-kept :kept) (:conflict-ours :ours) (:conflict-theirs :theirs))))
          (format stream "<span class=\"csd-conflict csd-conflict-~A\" id=\"" (attribute-text part))
          (write-escaped (conflict-id what part) stream)
          (format stream "\" data-conflict=\"~D\">" (conflict-region-number what))))))

(defun write-html-pieces (pieces stream)
  "Write PIECES, a list of (text marks ...), with an element for each
mark, nested as the marks are, all closed at the end."
  (let ((open '()))
    (dolist (piece pieces)
      (destructuring-bind (text marks &rest ignored) piece
        (declare (ignore ignored))
        ;; OPEN and MARKS are both innermost first; the outer part they
        ;; share stays open.
        (let ((shared (loop for a in (reverse open)
                            for b in (reverse marks)
                            while (equal a b)
                            count t)))
          (loop while (> (length open) shared)
                do (close-element (pop open) stream))
          (dolist (mark (nthcdr shared (reverse marks)))
            (push mark open)
            (open-element mark stream)))
        (write-escaped text stream)))
    (loop while open
          do (close-element (pop open) stream))))

;;; The views.

(defun html-inline (parts stream context layout base-starts target-starts)
  "Write the inline view of PARTS: a pre for each hunk, under its header."
  (html-pieces-inline (loop for part in parts
                            for marks = (html-marks part layout)
                            unless (eq marks :hidden)
                              collect (list (part-text part) marks
                                            (part-base-start part) (part-target-start part)))
                      stream context base-starts target-starts))

(defun html-pieces-inline (pieces stream context base-starts target-starts)
  "Write the inline view of PIECES, each (text marks base-start
target-start): a pre for each hunk, under its header."
  (let* ((lines (coerce (piece-lines pieces) 'vector))
         (hunks (hunks (length lines) (lambda (i) (changed-line-p (aref lines i))) context)))
    (dolist (hunk hunks)
      (let ((in-hunk (loop for i from (car hunk) below (cdr hunk) append (aref lines i))))
        (write-string "<div class=\"csd-hunk\">" stream)
        (when context
          (flet ((side (key starts)
                   (let ((offsets (remove nil (mapcar key in-hunk)))
                         (ends (loop for piece in in-hunk
                                     when (funcall key piece)
                                       collect (+ (funcall key piece)
                                                  (code-point-length (first piece))))))
                     (if offsets
                         (span-lines starts (reduce #'min offsets) (reduce #'max ends))
                         (values 0 0)))))
            (multiple-value-bind (base-line base-count) (side #'third base-starts)
              (multiple-value-bind (target-line target-count) (side #'fourth target-starts)
                (format stream "<p class=\"csd-hunk-head\">@@ -~D,~D +~D,~D @@</p>"
                        base-line base-count target-line target-count)))))
        (write-string "<pre class=\"csd-text\">" stream)
        (write-html-pieces in-hunk stream)
        (format stream "</pre></div>~%")))))

(defun cell-pieces (line)
  "The pieces of LINE, one line of one side, without its line end."
  (loop for (text . rest) in line
        for trimmed = (string-right-trim '(#\Linefeed #\Return) text)
        when (plusp (length trimmed))
          collect (cons trimmed rest)))

(defun html-side-by-side (parts stream context layout base-starts target-starts)
  "Write the side-by-side view of PARTS: a table with a row for each line
of each side."
  (let* ((logical (logical-lines parts layout base-starts target-starts
                                 #'part-marks #'html-side-marks))
         (hunks (hunks (length logical) (lambda (i) (getf (aref logical i) :changed)) context)))
    (format stream "<table class=\"csd-side-by-side\">~%")
    (dolist (hunk hunks)
      (when context
        (let ((first (aref logical (car hunk))))
          (format stream "<tr class=\"csd-hunk-head\"><td colspan=\"2\">@@ -~D +~D @@</td></tr>~%"
                  (getf first :base-line) (getf first :target-line))))
      (loop for i from (car hunk) below (cdr hunk)
            for block = (aref logical i)
            do (let ((lefts (getf block :base))
                     (rights (getf block :target)))
                 (loop for k from 0 below (max (length lefts) (length rights))
                       do (write-string "<tr><td class=\"csd-base\">" stream)
                          (write-html-pieces (cell-pieces (nth k lefts)) stream)
                          (write-string "</td><td class=\"csd-target\">" stream)
                          (write-html-pieces (cell-pieces (nth k rights)) stream)
                          (format stream "</td></tr>~%")))))
    (format stream "</table>~%")))

;;; The stylesheet.

(defparameter *stylesheet*
  ".csd-diff { font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  font-size: 13px; color: #1f2328; background: #ffffff; }
.csd-head { font-family: system-ui, sans-serif; margin: 0 0 0.5em; }
.csd-hunk { margin: 0 0 1em; }
.csd-hunk-head { margin: 0; padding: 0 0.5em; color: #57606a; background: #ddf4ff; }
.csd-text { margin: 0; padding: 0.5em; white-space: pre-wrap; tab-size: 8; }
.csd-change { text-decoration: none; border-radius: 2px; }
.csd-delete { color: #82071e; background: #ffebe9; text-decoration: line-through; }
.csd-insert { color: #116329; background: #dafbe1; }
.csd-move-from, .csd-move-to { color: #0550ae; background: #ddf4ff; }
.csd-move-from { text-decoration: line-through; }
.csd-wrap, .csd-unwrap { color: #6639ba; background: #fbefff; }
.csd-unwrap { text-decoration: line-through; }
.csd-layout { background: #fff8c5; }
.csd-change[data-side]::after { content: attr(data-side); font-size: 0.6em;
  vertical-align: super; opacity: 0.75; }
.csd-conflict { background: #fff1e5; }
.csd-conflict-label { color: #953800; font-weight: bold; text-decoration: none; }
.csd-link { text-decoration: none; color: inherit; }
.csd-link::before { content: attr(data-label); font-size: 0.75em; vertical-align: super; }
.csd-side-by-side { border-collapse: collapse; width: 100%; table-layout: fixed; }
.csd-side-by-side td { vertical-align: top; white-space: pre-wrap; tab-size: 8;
  padding: 0 0.5em; width: 50%; }
.csd-side-by-side td.csd-base { border-right: 1px solid #d0d7de; }
@media (prefers-color-scheme: dark) {
  .csd-diff { color: #e6edf3; background: #0d1117; }
  .csd-hunk-head { color: #9198a1; background: #121d2f; }
  .csd-delete { color: #ffdcd7; background: #67060c; }
  .csd-insert { color: #aff5b4; background: #033a16; }
  .csd-move-from, .csd-move-to { color: #cae8ff; background: #0c2d6b; }
  .csd-wrap, .csd-unwrap { color: #e2d4fd; background: #3c1e70; }
  .csd-layout { background: #4b3b00; }
  .csd-conflict { background: #3d2100; }
  .csd-conflict-label { color: #ffa657; }
  .csd-side-by-side td.csd-base { border-right-color: #3d444d; }
}
"
  "The default stylesheet.  It is ASCII, so it reads the same in any
encoding.")

(defun html-stylesheet ()
  "The default stylesheet of RENDER-HTML, as a string of CSS."
  *stylesheet*)

(defun write-stylesheet (pathname)
  "Write the default stylesheet of RENDER-HTML to the file PATHNAME,
replacing it if it exists, and return PATHNAME.  The stylesheet is ASCII,
so the file reads the same in any encoding.  It is written as text, with
the line ends the Lisp writes on its system: CR LF on LispWorks for
Windows, for one."
  (with-open-file (out pathname :direction :output :if-exists :supersede
                                :if-does-not-exist :create)
    (write-string *stylesheet* out))
  pathname)

;;; RENDER-HTML.

(defun check-html-options (style context page stylesheet title id-prefix)
  (check-text-options style context 5)
  (loop for (datum type) in (list (list page '(member t nil))
                                  (list stylesheet '(or (member t nil) string))
                                  (list title '(or null string))
                                  (list id-prefix 'string))
        do (unless (typep datum type)
             (error 'structural-diff-type-error :datum datum :expected-type type))))

(defun write-page-head (stream title stylesheet)
  "Write the start of a whole page, up to its body, titled TITLE, with the
default stylesheet when STYLESHEET is T and a link to STYLESHEET when it
is a string."
  (format stream "<!DOCTYPE html>~%<html lang=\"en\">~%<head>~%<meta charset=\"utf-8\"/>~%<title>")
  (write-escaped (or title "cl-structural-diff") stream)
  (format stream "</title>~%")
  (cond ((stringp stylesheet)
         (write-string "<link rel=\"stylesheet\" href=\"" stream)
         (write-escaped stylesheet stream)
         (format stream "\"/>~%"))
        (stylesheet
         (format stream "<style>~%~A</style>~%" *stylesheet*)))
  (format stream "</head>~%<body>~%"))

(defun write-diff-head (stream classes description summary)
  "Write the start tag of the div of DESCRIPTION, of CLASSES, and the
paragraph of its SUMMARY."
  (format stream "<div class=\"~A\"" classes)
  (when (description-definition description)
    (write-string " data-definition=\"" stream)
    (write-escaped (attribute-text (description-definition description)) stream)
    (write-string "\"" stream))
  (format stream " data-level=\"~A\">~%<p class=\"csd-head\">"
          (attribute-text (description-level description)))
  (write-escaped summary stream)
  (format stream "</p>~%"))

(defun write-html (description stream style context layout page stylesheet title id-prefix)
  "Write the HTML of DESCRIPTION, a description of source, to STREAM."
  (let ((parts (description-parts description))
        (*opened* (make-hash-table :test 'equal))
        (*prefix* id-prefix))
    (multiple-value-bind (base-text target-text) (side-texts parts)
      (let ((base-starts (line-starts base-text (code-point-offsets base-text)))
            (target-starts (line-starts target-text (code-point-offsets target-text))))
        (when page
          (write-page-head stream title stylesheet))
        (write-diff-head stream (format nil "csd-diff csd-~A" (attribute-text style))
                         description (summary description layout))
        (if (eq style :inline)
            (html-inline parts stream context layout base-starts target-starts)
            (html-side-by-side parts stream context layout base-starts target-starts))
        (format stream "</div>~%")
        (when page
          (format stream "</body>~%</html>~%"))))))

(defun render-html (base script &key (style :inline) (context 3) layout (page t) (stylesheet t)
                                     title (id-prefix "csd") stream)
  "Show SCRIPT, an edit script or a list of edits, on the source BASE, a
string or a tree READ-SOURCE made, as HTML: to STREAM when it is given,
returning NIL, and as a new string, which is returned, when it is not.

With PAGE true it is a whole page, titled TITLE or cl-structural-diff,
with the default stylesheet in it when STYLESHEET is T, a link to
STYLESHEET when it is a string, and no stylesheet when it is NIL; with
PAGE NIL it is a fragment to embed, a div of class csd-diff.  STYLE,
CONTEXT and LAYOUT are as RENDER-SOURCE-DIFF takes them: :INLINE gives a
pre for each hunk, and :SIDE-BY-SIDE a table with the base on the left.
The first paragraph names the definition and the level and counts the
changes.  Each change is a del or an ins element with the classes
csd-change, csd-<mark> and csd-kind-<kind>, and the attributes
data-change, data-kind, data-level, data-group, data-definition and
data-fallback; ids start with ID-PREFIX, and the two ends of a move link
to each other.  All compared text is escaped.  An error of type
EDIT-ERROR is signalled when the edits don't fit BASE, and one of type
STRUCTURAL-DIFF-TYPE-ERROR when an argument is of the wrong type."
  (check-html-options style context page stylesheet title id-prefix)
  (let ((description (source-description base script)))
    (flet ((render (out)
             (write-html description out style context layout page stylesheet title id-prefix)))
      (if stream
          (progn (render stream) nil)
          (with-output-to-string (out nil :element-type 'character)
            (render out))))))

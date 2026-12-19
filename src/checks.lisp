;;;; src/checks.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; CHECK-OUTPUT-TARGETS: the check that every output target shows a
;;;; diff as its description says, for any definition and level.  It is a
;;;; plain function that needs no test framework, so that a later level or
;;;; syntax can run it on its own diffs, as the tests of this library do.
;;;;
;;;; It renders a diff of source on all four targets and lists every
;;;; place where a rendering does not name the definition and the level,
;;;; where a change the description holds does not show as its kind, or
;;;; where what the level sets aside as equal (at level 1, layout) shows
;;;; when it was not asked for.

(in-package #:cl-structural-diff/rendering)

(defun walk-markers (object function)
  "Call FUNCTION on every marker in the marker tree OBJECT."
  (cond ((typep object 'marker)
         (funcall function object)
         (dolist (part (marker-parts object))
           (walk-markers part function)))
        ((typep object 'source-form)
         (dolist (part (source-form-parts object))
           (walk-markers part function)))
        ((consp object)
         (walk-markers (car object) function)
         (walk-markers (cdr object) function))
        ((and (vectorp object) (not (stringp object)))
         (map nil (lambda (part) (walk-markers part function)) object))))

(defun marker-kinds (kind)
  "The kinds of marker that show a change of KIND in the marker tree."
  (case kind
    (:move '(:move-from :move-to))
    (t (list kind))))

(defun html-elements (html)
  "The elements of changes in HTML, a string RENDER-HTML made: a list of
(mark change-number kind), one for each start tag."
  (let ((elements '())
        (start 0))
    (loop for open = (search "class=\"csd-change csd-" html :start2 start)
          while open
          do (let* ((mark-start (+ open (length "class=\"csd-change csd-")))
                    (mark-end (position #\Space html :start mark-start))
                    (kind-start (+ mark-end (length " csd-kind-")))
                    (kind-end (position #\" html :start kind-start))
                    (number-start (+ (search "data-change=\"" html :start2 kind-end)
                                     (length "data-change=\"")))
                    (number-end (position #\" html :start number-start)))
               (push (list (subseq html mark-start mark-end)
                           (parse-integer html :start number-start :end number-end)
                           (subseq html kind-start kind-end))
                     elements)
               (setf start number-end)))
    (nreverse elements)))

(defun html-element (mark change)
  "The element HTML-ELEMENTS lists for MARK, a kind of mark, of CHANGE."
  (list (if (member mark '(:layout-old :layout-new)) "layout" (attribute-text mark))
        (change-number change)
        (attribute-text (change-kind change))))

(defun check-output-targets (base script &key layout)
  "Check that every output target shows SCRIPT, an edit script or a list
of edits, on the source BASE, a string or a tree READ-SOURCE made, as its
description says: that the marker tree, the text view, the ranges and the
HTML each name the definition and the level; that each change shows on
each of them as its kind, its layout only when LAYOUT is true; and that
without LAYOUT, a diff whose changes are all of layout shows no change on
any of them.  The result is a list of what failed, each a property list
(:target target :change number :problem problem), or NIL when nothing
did.  An error of type EDIT-ERROR is signalled when the edits don't fit
BASE, and one of type STRUCTURAL-DIFF-TYPE-ERROR when BASE is not source."
  (let* ((description (source-description base script))
         (definition (description-definition description))
         (level (description-level description))
         (changes (description-changes description))
         (shown (remove-if (lambda (change) (and (eq (change-kind change) :layout) (not layout)))
                           changes))
         (markers (render-markers base script :trivia t))
         (text (render-source-diff base script :context nil :layout layout))
         (body (subseq text (1+ (position #\Newline text))))
         (ranges (multiple-value-list (source-changes base script :layout layout)))
         (html (render-html base script :page nil :context nil :layout layout))
         (problems '()))
    (flet ((problem (target problem &optional change)
             (push (list :target target :change (and change (change-number change)) :problem problem)
                   problems)))
      ;; The head of each.
      (unless (and (eq (getf (rest markers) :definition) definition)
                   (eql (getf (rest markers) :level) level))
        (problem :marker-tree :head))
      (unless (string= (subseq text 0 (position #\Newline text)) (summary description layout))
        (problem :text :head))
      (unless (equal (second ranges) (list :definition definition :level level))
        (problem :ranges :head))
      (unless (and (search (format nil "data-level=\"~A\"" (attribute-text level)) html)
                   (or (null definition)
                       (search (format nil "data-definition=\"~A\"" (attribute-text definition)) html))
                   (search (with-output-to-string (out)
                             (write-escaped (summary description layout) out))
                           html))
        (problem :html :head))
      ;; Each change.
      (let ((kinds '())
            (elements (html-elements html))
            (expected '()))
        (walk-markers markers (lambda (marker) (push (marker-kind marker) kinds)))
        (dolist (part (description-parts description))
          (let ((marks (html-marks part layout)))
            (unless (eq marks :hidden)
              (dolist (mark marks)
                (pushnew (cons (car mark) (cdr mark)) expected :test #'equal)))))
        (dolist (change shown)
          (let ((kind (change-kind change)))
            ;; The marker tree shows the changes of edits; a dot or a
            ;; space put in by the view has none.
            (when (and (change-edits change)
                       (not (subsetp (marker-kinds kind) kinds)))
              (problem :marker-tree :missing change))
            (unless (find-if (lambda (entry)
                               (and (eq (getf entry :kind) kind)
                                    (equal (getf entry :group) (change-group change))
                                    (eql (getf entry :level) (change-level change))))
                             (first ranges))
              (problem :ranges :missing change))
            (loop for (mark . owner) in expected
                  when (eq owner change)
                    do (unless (member (html-element mark change) elements :test #'equal)
                         (problem :html :missing change))
                       (unless (search (open-mark (cons (case mark
                                                          (:layout-old :delete)
                                                          (:layout-new :insert)
                                                          (t mark))
                                                        (second (change-group change)))
                                                  nil)
                                       body)
                         (problem :text :missing change)))))
        (unless (subsetp elements
                         (loop for (mark . change) in expected
                               collect (html-element mark change))
                         :test #'equal)
          (problem :html :extra)))
      ;; What the level sets aside shows only on request.
      (when (and (not layout) (every (lambda (change) (eq (change-kind change) :layout)) changes))
        (unless (string= body (side-text (view base script) #'in-target-p))
          (problem :text :layout-shown))
        (when (search "class=\"csd-change" html)
          (problem :html :layout-shown))
        (when (first ranges)
          (problem :ranges :layout-shown))
        (let ((any nil))
          (walk-markers (render-markers base script)
                        (lambda (marker) (declare (ignore marker)) (setf any t)))
          (when any
            (problem :marker-tree :layout-shown)))))
    (nreverse problems)))

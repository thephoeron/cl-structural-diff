;;;; tests/harness/random.lisp

;;;; Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
;;;; author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See cl-structural-diff/LICENSE for more
;;;; information.

;;;; A random number generator in integer arithmetic.  The standard gives
;;;; no portable way to seed RANDOM from a number, so the harness carries
;;;; its own generator: SplitMix64 (Steele, Lea and Flood, "Fast Splittable
;;;; Pseudorandom Number Generators", OOPSLA 2014, as Vigna's public-domain
;;;; splitmix64.c states it).  Every step is integer arithmetic modulo
;;;; 2^64, so one seed gives one stream on every implementation.

(in-package #:cl-structural-diff/harness)

(defstruct (rng (:constructor %make-rng (state)) (:copier nil) (:predicate nil))
  "The state of a SplitMix64 generator: an integer below 2^64."
  state)

(defun make-rng (seed)
  "A generator whose stream is fixed by SEED, an integer.  Only SEED modulo
2^64 counts."
  (%make-rng (ldb (byte 64 0) seed)))

(defun rng-next (rng)
  "The next value of RNG: an integer from 0 to 2^64 - 1."
  (let* ((state (ldb (byte 64 0) (+ (rng-state rng) #x9E3779B97F4A7C15)))
         (z state))
    (setf (rng-state rng) state)
    (setf z (ldb (byte 64 0) (* (logxor z (ash z -30)) #xBF58476D1CE4E5B9)))
    (setf z (ldb (byte 64 0) (* (logxor z (ash z -27)) #x94D049BB133111EB)))
    (logxor z (ash z -31))))

(defun rng-below (rng limit)
  "An integer from 0 to LIMIT - 1, each equally likely.  LIMIT is an
integer from 1 to 2^64.  Values of RNG at or above the largest multiple of
LIMIT are thrown away, so no result is favoured."
  (unless (typep limit '(integer 1 #x10000000000000000))
    (error 'type-error :datum limit :expected-type '(integer 1 #x10000000000000000)))
  (let ((bound (* limit (floor #x10000000000000000 limit))))
    (loop
      (let ((value (rng-next rng)))
        (when (< value bound)
          (return (mod value limit)))))))

(defun string-seed (string)
  "An integer below 2^64 computed from the character codes of STRING, by
the FNV-1a hash with 64-bit parameters.  It does not use SXHASH, whose
values differ between implementations."
  (let ((hash #xCBF29CE484222325))
    (loop for character across string
          do (setf hash (ldb (byte 64 0)
                             (* (logxor hash (char-code character)) #x100000001B3))))
    hash))

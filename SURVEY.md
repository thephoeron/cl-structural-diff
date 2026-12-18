# Novelty survey: CL-STRUCTURAL-DIFF (first surveyed under the working name CL-SEXP-DIFF)

Date: 2026-12-18, extended the same day (revision 1: wider scope, see "Extension"; revision 2: no new searches, see "Revision 2"; revision 3: Colin's decisions recorded, no new searches) · Step 2 of the pitch routine for the pitch [PITCH.md](PITCH.md) (in the pitch run's working folder, `claude/pitches/2026-12-18-sexp-diff.md`), method approved by Colin on 2026-12-13. This is an on-demand pitch for an idea Colin chose, not the daily run.
Author: Claude (written on request)

## Summary

**This is a metadata survey, not a full-text one.** It searched names, descriptions and symbols on Quickdocs and Ultralisp, the Quicklisp dist index (2026-11-29), GitHub code search and the web, then read 6 Quicklisp releases (size and MD5 checked against the index) and 9 GitHub repositories. Nothing downloaded was loaded or run. Everything downloaded was deleted after reading.

**Verdict: prior art found, so the idea is not novel by name. It is partly novel in what it would do.** Common Lisp code that diffs s-expressions exists in at least six places. None of it is in the Quicklisp dist, and I found none on Ultralisp. None of what I read aligns the children of a changed form, produces an edit script that can be applied, and offers any comparison above the level of text or `equal`, all three together.

**Colin's premise, checked.** Colin reported that what he found in past manual searches was "woefully incomplete". I can't check his past searches, so that stays his report. What this survey found supports it in part and disputes it in part:

- Supported for everything installable from Quicklisp or Ultralisp (text, sequence and object diffs only), and for `mw-diff-sexp` and `stdiff`, which are small and old.
- Disputed for two projects. GrammaTech's `resolve` is a large tree diff and merge system (its `ast-diff.lisp` alone is 4,372 lines). The `egao1980` diff-protocol family (copyright 2026, latest commits this month) does form-level diff and three-way merge of Common Lisp source on a lossless syntax tree, with tests. Both are incomplete in specific ways listed below, but neither is a toy.

**Closest prior art:** `egao1980/diff-backend-lisp-source` 0.2.2 with `egao1980/diff-protocol` 0.5.0 (MIT, GitHub only, commits dated 2026-12-09 and 2026-12-17). It matches top-level forms by definition key and merges three ways at form level. What it lacks, from reading its source: it reports a change inside a form only when both sides have the same node kind, the same child count and identical whitespace and comments between children. Otherwise the whole form or subform is one "modify". It compares by `string=` on text, so a reindent is a change. Its merge conflicts whenever both sides touch the same top-level form. It has no layer above text equality. That project is moving fast, so these gaps may close.

**Extension for the wider scope (revision 1), also metadata-only.** Colin renamed the library `cl-structural-diff` and added free text, other Lisp dialects and other popular languages to the roadmap. For that scope I found in Common Lisp: no structural diff or merge for Markdown, LaTeX or another Lisp dialect; one prose diff (`monkeylib-prose-diff`, 2010); `resolve` again for other languages; and the parts one would build from (parser libraries, Markdown parsers, a rudimentary TeX parser, tree-sitter bindings). Outside Common Lisp the scope is well covered for programming languages and thinly, as far as I looked, for prose. The details are under "Extension: the wider scope" below.

## What was searched

All searches were run on 2026-12-18. Counts are as the sites returned them.

**Quickdocs** (`https://quickdocs.org/-/search?q=<term>`, all HTTP 200):

| Term | Hits |
| --- | --- |
| diff | btrie, cache-while, cl-difflib, cl-html-diff, clos-diff, clump, database-migrations, diff, femlisp, ingot, jpl-queues, mgl-gpr, monkeylib-prose-diff, rutils, vivid-diff, with-contexts |
| merge | ingot, tailwind-merge |
| patch | ingot, quick-patch, quicklisp-https |
| sexp | meta-sexp, plump-sexp |
| tree | 24 systems, among them clast, concrete-syntax-tree, functional-trees, trees, ttt, utilities.print-tree; none a tree diff |
| delta | delta-debug |
| levenshtein | levenshtein, vas-string-metrics |
| walker | agnostic-lizard, doplus, hu.dwim.walker |
| rewrite | rewrite-cl, url-rewrite |
| compare, alpha, unify, matcher, semantic, ast | nothing relevant |
| sexp-diff, diff-sexp, tree-diff, difftastic, gumtree, ydiff, diff3, three-way, lcs, cst, refactor, edit-distance, alpha-equivalence | no hits |

Multi-word queries ("structural diff", "edit distance", "tree edit") returned nothing, so single words were used.

**Ultralisp** (`https://ultralisp.org/search/?query=<term>`, all HTTP 200; the site reported 2,446 projects):

| Term | Hits |
| --- | --- |
| diff | gigamonkey/monkeylib-prose-diff, sharplispers/diff, krzysz00/clos-diff, agrostis/diff-match-patch, shamazmazum/cl-forward-diff (automatic differentiation, unrelated) |
| sexp-diff, diff-sexp | the diff libraries above plus vy/meta-sexp, Shinmera/plump-sexp, sexp-config, sexp-store. Ultralisp splits a hyphenated query into words. |
| tree-diff | also garlic0x1/cl-treesitter, GrammaTech/functional-trees |
| merge, patch, structural, three-way, edit-script, alpha-equivalent, levenshtein | nothing relevant |
| diff3, gumtree, difftastic | no results |

**Quicklisp dist index** (`releases.txt`, 2026-11-29, 2,437 lines): names containing diff, sexp, resolve or breeze are cl-difflib, cl-html-diff, clos-diff, diff, meta-sexp, monkeylib-prose-diff, plump-sexp, vivid-diff. Not in the index: mw-diff-sexp, diff-match-patch, resolve, stdiff, sexp-diff, any diff-protocol system.

**GitHub code search** (limited to Common Lisp):

| Query | Results | Worth noting |
| --- | --- | --- |
| `diff-sexp` | 17 | michaelw/mw-diff-sexp and copies of it vendored into weblocks (two forks), rigidus/moto, rigidus/solipsism, sgrove/tunes, MBcode/LispUtils, MBcode/kmp, html/m-katya-site |
| `sexp-diff` | 19 | GrammaTech/resolve, egao1980/diff-protocol, egao1980/revision-protocol, egao1980/cl-stack-code |
| `"tree diff"` | 28 | GrammaTech/resolve, chiku-samugari/stdiff, the egao1980 repositories, genworks/ingot |
| `"three-way merge"` | 18 | egao1980/diff-backend-lisp-source, egao1980/diff-protocol, genworks/ingot |
| `"edit script"` | 10 | resolve, diff-protocol, ingot |
| `"tree edit distance"` | 9 | mw-diff-sexp and its copies, jborkowski/macro-gym, marcus3santos/CodeGrader |
| `zhang-shasha` | 2 | jborkowski/macro-gym |
| `"ast-diff"` | 66 | GrammaTech/resolve (14) |
| `"structural diff"` | 21 | nothing that looked relevant by repository name; not opened |
| `"semantic diff"` | 50 | nothing that looked relevant by repository name; not opened |
| `"alpha-equivalent"` | 30 | theorem provers and Coalton; no diff tool |
| `cl-sexp-diff`, `cl-formdiff`, `cl-form-diff` | 0 each | naming check |

**Web:** searches confirmed `mw-diff-sexp` on CLiki and turned up ports of it or namesakes in Racket, Chicken Scheme and OCaml, a FOSDEM 2021 talk, the CMU AI Repository's source comparison tools, difftastic, Mergiraf and SemanticDiff.

**Earlier sessions and chats:** a search of earlier sessions for this idea found nothing.

### Failed searches

The GitHub repository search API failed on every query (thirteen tries across the run and its extension: twelve HTTP 502 and one 504). This matches earlier runs. GitHub code search worked and was used instead. **This lowers confidence**: a repository whose files never contain the searched phrases would be missed.

### Refused sites

In the first run: none. Every site opened: quickdocs.org, ultralisp.org, beta.quicklisp.org, github.com, arxiv.org, archive.fosdem.org, www.cs.cmu.edu, semanticdiff.com, martinfowler.com, mergiraf.org, docs.rs, csaws.cs.technion.ac.il.

In the extension: **spec.commonmark.org** was refused by the workspace network settings for direct download (the proxy answered 403 and said this session's network settings don't allow the host). The current CommonMark spec (0.31.2) was read instead from the project's source on raw.githubusercontent.com, which is allowed. The other sources of the extension opened: the tree-sitter documentation, mergiraf.org, the HyperSpec, Overleaf, Wikibooks (through a stored copy), a UAX #29 draft on unicode.org, the latexdiff manual page and arxiv.org.

## Dist hits worth noting

Each archive was downloaded, checked for size and MD5 against `releases.txt` by a small SBCL script, extracted into its own empty folder, read and deleted.

| System | Dist | What it is | Overlap |
| --- | --- | --- | --- |
| `vivid-diff` 2.0.0 (MIT) | Quicklisp | "Colored object diff viewer", meant for test frameworks. `mismatch-sexp` walks two objects and marks mismatches for coloured printing. Treats uninterned symbols as equal. | Low to medium. Its list method compares `car` with `car` and `cdr` with `cdr`, so one inserted element marks everything after it. No edit script, no patch, no source text. Its own README table says it has no patch. |
| `rewrite-cl` 0.1.0 (MIT) | Quicklisp | Reads CL source into nodes that keep whitespace and comments, with zippers for editing, and writes it back unchanged. Depends only on alexandria. | Not a diff. It is a candidate reader to build on. Its parser uses `find-symbol` and `make-symbol`; I found no `intern` call, but I did not study its coverage of reader syntax. |
| `cl-difflib` (MIT) | Quicklisp | Sequence diff in unix style (per vivid-diff's table). | Text and sequence level only. Read at system-definition level only. |
| `diff` | Quicklisp | Text file diff in unix style (per vivid-diff's table). | Text level only. Read at system-definition level only. |
| `clos-diff` (GPL v3 or later) | Quicklisp | Diffs and patches CLOS instances, recursively, in a compact form. | Objects, not code. GPL. |
| `trivial-macroexpand-all` (Unlicense) | Quicklisp | Calls each implementation's `macroexpand-all`. | Not a diff. Relevant to comparing expansions (semantic level 5 in the pitch). |
| `delta-debug`, `cl-html-diff` | Quicklisp | Delta debugging; HTML diff. | Named in earlier surveys; not reopened. |
| `monkeylib-prose-diff` | Quicklisp | Prose diff to HTML. | Not reopened in the first run. Read for the extension; see below. |

A release named `sel` is in the index. I did not open it, so I can't confirm it is GrammaTech's software-evolution-library, which `resolve` depends on. Ultralisp's search does list `GrammaTech/sel` under "tree-sitter", which makes it likely.

## GitHub hits worth noting

Each repository was cloned read-only into its own empty folder, read and deleted. Commit ids are the heads I read.

| Repository | What it is | Overlap |
| --- | --- | --- |
| `michaelw/mw-diff-sexp` (31fec67, 2013; code dated 2005; MIT-style COPYING, though the system file says BSD-style and the source header says public domain) | 211 lines, one export, `diff-sexp`. A recursive Levenshtein-like edit distance over proper lists. Returns the merged tree with `#+new` and `#-new` markers. | High for in-memory lists. Lacks: source text, comments, positions and packages; an edit script as data; patch; moves; merge; tests. Vectors and arrays are opaque. No memoization of subtree pairs. Its own TODO lists moved subtrees, a test harness and a better algorithm. Read in full. |
| `egao1980/diff-protocol` 0.5.0 (fd23413, 2026-12-17, MIT) | "Diffs as values": a change tree of add, remove, modify and move that can be applied, inverted, composed, rebased and merged three ways, with engines for s-expressions, text and file trees. About 3,000 lines, no dependencies, Rove tests. | High as a protocol. Its s-expression engine diffs lists by position (common indexes are modifies, then tail removes and tail adds), so one element inserted at the front makes every later element a modify. Plists are diffed by key. Read: README and the s-expression engine. |
| `egao1980/diff-backend-lisp-source` 0.2.2 (be13e24, 2026-12-09, MIT) | A diff-protocol engine for CL source on a lossless syntax tree. Keys top-level forms (`defun foo`, `defmethod m :around (c t)`), detects added, removed, modified and moved forms, and merges three ways. Never evaluates. Depends on Eclector through `lisp-source-protocol`. | **The closest.** Gaps are in the Summary. Read: README, `align.lisp`, the head of `merge.lisp`. |
| `egao1980/lisp-source-protocol` 0.4.7 (b221448, 2026-12-13, MIT) | Lossless Eclector syntax tree, recovery from broken files, static analysis, structural editing by edit plans. Never evaluates or interns. | Not a diff. A second candidate reader. Read: README only. |
| `GrammaTech/resolve` (bf5f32c, 2022-07-15, **GNU Affero GPL v3**) | "Software AST-based diff calculation, display, and automated resolution." Tree diff, patch and three-way merge over tree-sitter syntax trees, with command line tools and servers. The README lists C, C++, JavaScript, Python, TypeScript and Rust. | High in technique. Lacks for this purpose: a licence compatible with reuse in an MIT library; Common Lisp in its README's language list (its code does reference a Lisp software class, which I did not trace); portability (its build notes name SBCL and it sits on a large dependency stack); a Quicklisp release. Its README says printed diffs are unreliable with irregular indentation. Read: README, licence, system file, the header and outline of `ast-diff.lisp`. |
| `chiku-samugari/stdiff` 0.6.0 (3155269, 2014-11-27, MIT) | "Symbol Tree Diff", 646 lines. Marks new, lost, referenced and cited subtrees, which looks like move detection by route distance. | Medium. The README holds only author and licence. It depends on the author's own utility libraries. No tests beyond a scratch file. I read the function list and part of the source, not all of it. |
| `jborkowski/macro-gym` (96f7719, 2026-05-12, MIT) | A grader for macro-writing models. `lisp/ted.lisp` is Zhang–Shasha tree edit distance over s-expressions, 277 lines. | Low. It returns a similarity number, not a diff. It caps trees at 200 nodes and calls `sb-ext` directly. |
| `genworks/ingot` (2e04d03, 2026-10-28, MIT) | Git in Common Lisp: tree diffs by path, line diffs by Myers, diff3 merges of text. | None at the s-expression level. It is what matched "tree diff". |
| `egao1980/revision-protocol` 0.4.0 | A revision graph protocol over diff-protocol. | None. README only. |

Not opened: `agrostis/diff-match-patch` (sequence diff, per vivid-diff's table), `fstamour/breeze`, `marcus3santos/CodeGrader`, `arthev/spiclum`, and the repositories behind the "structural diff" and "semantic diff" phrase hits.

## Other-language prior art

Read today unless marked.

- **difftastic** (Rust, MIT; README of 0.72.0 read). A structural diff for display. Its README says it does not generate patches, does not address merging, and always treats order as important. I believe it supports Common Lisp through a tree-sitter grammar, but the README I read does not list languages, so that is from memory.
- **Mergiraf** (Rust; architecture and language pages read). A syntax-aware git merge driver. It follows Spork's design and uses GumTree's matching, with fallback to line merging. Its language list has no Lisp of any kind.
- **Spork** (Java; arXiv 2202.05329). The arXiv page shows one version only (v1, 2022-02-10) and the DOI 10.1109/TSE.2022.3143766, with no journal reference field. I did not read the published journal text, so I can't say whether it differs from the preprint.
- **SemanticDiff** (commercial; its 2024-02-05 blog post read). Sets "semantic" apart from "structural" by ignoring changes that don't alter logic, detecting moves and grouping renames.
- **FOSDEM 2021 talk**, "Semantically meaningful S-expression diff" by Arun Isaac (abstract read). An early prototype meant to replace `git diff` for Lisp projects. The abstract names no algorithm. I did not check whether the prototype was developed further.
- **CMU AI Repository, `lang/lisp/code/tools/src_cmp/`** (index pages read, source not read): Mark Kantrowitz's Source Compare (1991, a "diff" for CL that can ignore whitespace and some comments), Stuart Watt's s-expression diff using Series (1994), and an InterLisp comparison tool.
- **Racket, Chicken Scheme and OCaml `sexp-diff` packages**: seen in search results only, not read.
- From memory, not opened today: GumTree, the Zhang–Shasha and Chawathe et al. algorithms, Clojure's autochrome and editscript.

## Extension: the wider scope (revision 1)

Run on 2026-12-18 after Colin added free text (plain text, comment text, Markdown, LaTeX), other Lisp dialects and other popular languages to the roadmap, with one syntax definition language. **Still metadata-only**, by the same method, and thinner than the first run: it asks "does a Common Lisp library already do this", not "what is the best tool in any language".

### Searches

All HTTP 200 unless marked.

**Quickdocs:**

| Term | Hits |
| --- | --- |
| markdown | 3bmd, adp-github, cl-markdown, commondoc-markdown, markdown.cl |
| latex | latex-table |
| tex | about 50 systems by substring, among them plump-tex, monkeylib-prose-diff, diff, esrap, cl-yacc, cluffer, uax-9; none a TeX diff |
| prose | monkeylib-prose-diff |
| segment | cl-wordcut |
| unicode | cl-drawille, cl-emoji, cl-scsu, cl-unicode, lambda-reader, uax-14, uax-15, uax-9. **No system for UAX #29 (word and sentence boundaries).** |
| grammar | esrap, esrap-liquid, esrap-peg, parseq, parser.common-rules, quick-plot |
| peg | esrap-peg |
| parser | many, among them 3bmd, cl-yacc, cl-earley-parser, cl-parser-combinators, cl-markless, concrete-syntax-tree, esrap, maxpc, js-parser |
| clojure | arrow-macros, arrows, cl-oju, clj, clj-arrows, clj-con, clj-re, com.clearly-useful.protocols, hashtrie. Clojure-style utilities; no Clojure reader or diff. |
| scheme | binascii, cl-scsu, file-types, inheriting-readers, letrec, mbe, recur. Nothing relevant. |
| json, yaml | many parsers; no diff |
| tree-sitter, treesitter, sentence, tokenize, tokenizer, elisp, edn, wdiff, word-diff, cl-structural-diff, structural-diff | no hits |

**Ultralisp:**

| Term | Hits |
| --- | --- |
| markdown | 40ants/commondoc-markdown, 40ants/doc, adp-github, Shinmera/staple, garlic0x1/markcl, orthecreedence/markdown.cl and others; parsers and document generators |
| latex | Shirakumo/cl-markless, tpapp/latex-table, mmontone/erudite, inters/geneva and others; generators, no diff |
| tree-sitter | GrammaTech/sel, garlic0x1/cl-treesitter, plus unrelated tree libraries |
| grammar | jech/cl-yacc, scymtym/esrap, chumsley/jwacs and others |
| prose | gigamonkey/monkeylib-prose-diff |
| segmentation | veer66/cl-wordcut, mekong-lang/wordcutl (Thai word cutting) and others |
| tokenizer | aosync/tokbuf, g000001/tagger |
| clojure | dtenny's clj-* libraries, cl-oju and others; no reader or diff |
| scheme | chebert/schemeish, g000001's SRFI libraries and others; no reader-level diff |
| sentence, elisp | nothing relevant |
| edn | no results. Colin's own cl-edn is not on Ultralisp's search under that term. |

**Quicklisp dist index** (2026-11-29): present are 3bmd, cl-markless, cl-unicode, cl-wordcut, esrap, maxpc, monkeylib-prose-diff, parseq, plump-tex, sel, uax-14. Absent are cl-treesitter, cl-tree-sitter and cl-edn. No release name contains "structural".

**GitHub code search** (limited to Common Lisp):

| Query | Results | Worth noting |
| --- | --- | --- |
| `"cl-structural-diff"` | 0 | naming check |
| `"structural-diff"` | 4 | FelizNavidad48/ourro (`src/genome/diff.lisp` and its test), njaremko/clpm (`src/sexpr_edit.lisp`, `packages.lisp`). **Not opened.** |
| `"word diff"` | 24 | egao1980/tui-markdown (`src/diff.lisp`) among unrelated hits. Not opened. |
| `"sentence boundary"` | 17 | ACL2's kestrel Unicode books (sentence boundaries), eslick/cl-langutils (tokenizer). Not opened. |
| `"latexdiff"`, `"markdown diff"` | 0 each | |

GitHub repository search for `cl-structural-diff in:name` failed again (HTTP 502).

### Read for the extension

Quicklisp archives, each downloaded, checked for size and MD5 against `releases.txt` by the same SBCL script, extracted into its own empty folder, read and deleted. One GitHub clone, read and deleted. Nothing was loaded or run.

| System | What it is | Overlap with the wider scope |
| --- | --- | --- |
| `monkeylib-prose-diff` (Peter Seibel, 2010, BSD-style COPYING, 1,049 lines, depends on cl-ppcre) | A prose diff. Its README calls it a "work in progress", argues that prose needs better than a line diff, says it shows sections "moved and also edited", and describes an N² comparison of differing paragraphs. Output is HTML. | **The one Common Lisp prose diff found.** No edit script as data, no patch, no merge, no sentence model that I saw, HTML only. Read: README and file list, not every function. |
| `plump-tex` (Shinmera, zlib licence, 256 lines) | By its own description a "rudimentary parser turning TeX-like syntax into a Plump DOM". | A starting point for reading LaTeX at most. Not a diff. Losslessness not checked. |
| `esrap` | A packrat parser for parsing expression grammars. Its README lists functions as terminals, semantic predicates and left recursion. | A candidate engine for the grammar part of a definition language. Not a diff. Licence not confirmed from the system file (MIT from memory). |
| `3bmd` (MIT) | Markdown to HTML through an `esrap` grammar taken from peg-markdown. Its README says CommonMark support isn't planned. | A Markdown parser for the original dialect. Not a diff, and not CommonMark. |
| `parseq` (GPL v2) | Parsing expression grammars over strings, vectors, lists and nested trees. | Not a diff. The licence rules it out as a dependency of an MIT library. |
| `garlic0x1/cl-treesitter` (5bc751b, 2025-03-01, MIT-style licence; GitHub and Ultralisp, not in Quicklisp) | CFFI bindings to tree-sitter with a small C shim. Depends on cffi and trivial-garbage. Language grammars are loaded as foreign libraries. | The route to other popular languages through tree-sitter grammars, at the cost of C libraries. Not a diff. |

`resolve` (already in the first run) is the existing Common Lisp answer for other languages: tree diff and merge over tree-sitter trees for C, C++, JavaScript, Python, TypeScript and Rust, under the AGPL.

### Tools outside Common Lisp

Read today unless marked.

- **tree-sitter** (documentation page "External Scanners" read). Grammars are declared in a DSL, and tokens "impossible or inconvenient to describe with a regular expression" (the page's examples: Python indentation, Bash and Ruby heredocs, Ruby percent strings) are handled by a scanner written in C. This is the working precedent for a declarative language with an escape hatch.
- **Mergiraf** (page on adding a language read). A language is a small profile: the tree-sitter grammar, file extensions, commutative parents and signatures, and optionally atomic nodes, injections, flattened nodes and extra comment nodes. This is the nearest thing I found to the pitch's "diff-facing declarations", in Rust, for merge.
- **LastMerge** (arXiv 2507.19687; abstract page read). "A generic structured merge tool that can be configured through a thin interface". Reports "no evidence that generic structured merge significantly impacts merge accuracy" in comparisons with Java-specific tools. The arXiv page shows one version (v1, 2025-07-25) and no journal reference or DOI, so I treat it as an unreviewed preprint and can't say whether a published version exists.
- **MergirafSemi** (arXiv 2608.11345; abstract page read). Language-agnostic semistructured merge. The arXiv page shows two versions (v1 2026-08-11, v2 2026-08-24) and no journal reference or DOI. I did not compare the versions.
- **latexdiff** (manual page for 1.4.0 read). Word-level diff of LaTeX body text, with the preamble compared line by line. The manual says "the algorithm has no detailed knowledge of LaTeX", that it assumes braces after a command are its arguments, and that verbatim content "will not be processed in any way". It lists known problems with math, tables and citations. No merge.
- **CommonMark spec** 0.31.2 (appendix "A parsing strategy" read). Parsing "has two phases": block structure line by line, then inlines. I found no formal grammar for the language in it.
- **UAX #29** (draft of revision 42 read, not the final annex). Default word and sentence boundary rules, with tailoring expected.
- **difftastic**, from the first run: display only, many languages through tree-sitter.
- From memory, not opened: wdiff and `git diff --word-diff`, dwdiff, pandiff, the tree-sitter grammars for Markdown and LaTeX, GumTree's per-language tree generators, GitHub's Semantic, ast-grep, Jane Street's patdiff.

### What the extension found

- **Free text.** One old Common Lisp prose diff, with HTML output and no merge. No UAX #29 segmentation library in the dists searched. Outside Common Lisp, word-level diffs are common (from memory) and I did not find a tool that models paragraphs, sentences and words as a tree and merges on it. I did not search widely enough to say none exists.
- **Markdown and LaTeX.** Parsers exist in Common Lisp. No diff or merge found. latexdiff is the established tool outside it, word-level and without merge.
- **Other Lisp dialects.** No Common Lisp library found that reads Scheme, Emacs Lisp or Clojure source losslessly, and none that diffs them.
- **Other popular languages.** Covered in Common Lisp by `resolve` (AGPL) and outside it by difftastic, Mergiraf and their relatives. This part of the scope is the least novel.
- **A syntax definition language for diffing.** Not found in Common Lisp. Outside it, tree-sitter grammars plus Mergiraf-style profiles are the same idea split across two tools and two languages (a grammar DSL with C scanners, and Rust profiles).

## Demand

- `mw-diff-sexp` was vendored into at least seven other repositories (code search above), which suggests people needed it and had no packaged option.
- `vivid-diff` exists because test frameworks want to show where two forms differ.
- The idea was ported or rebuilt in Racket, Chicken and OCaml, and prototyped again for FOSDEM 2021.
- Two independent 2026 projects (macro-gym, diff-protocol) wrote their own s-expression comparison.
- Inside this project, cl-falsify's postponed "change isolation" needs to diff two versions of a file "by top-level form and then by subform" and apply subsets of the changes.

I found no download or usage numbers, so demand is argued from repeated reinvention, not measured.

## Naming check

**`cl-structural-diff`** (the name Colin chose in revision 1): no hit on Quickdocs (`cl-structural-diff`, `structural-diff`), no release name containing "structural" in the Quicklisp index, and 0 results in GitHub code search for the quoted name. GitHub repository search by name failed (HTTP 502), so a repository of that name is not ruled out. Four code-search hits use the phrase "structural-diff" as an internal name in two unrelated repositories, not opened.

The first run checked the working name `cl-sexp-diff`: no hit on Quickdocs, in the Quicklisp index or in GitHub code search. Repository search by name could not be run. `sexp-diff` alone is taken in Racket, Chicken and OCaml, and `mw-diff-sexp` and `stdiff` exist in CL.

## What this changes in the pitch

- The pitch keeps the idea, per Colin's rule, and names the prior art in its status line and in a "Prior art" section.
- The pitch's claim narrows from "CL has no structural diff" to the specific things nothing found does: alignment inside a form, a patchable edit script over both in-memory forms and source text, comparison that ignores formatting, and layers above that.
- Form-level three-way merge is no longer new, since `diff-backend-lisp-source` does it. The merge worth adding is merge inside a form, which supports making merge the second milestone.
- The pitch has to say why this is not a contribution to `diff-backend-lisp-source` or an engine for `diff-protocol`. It does, and leaves that choice to Colin.

From the extension:

- The pitch's premise check on "a single syntax definition language" rests on the sources above: it holds with an escape hatch into Lisp code and not as a purely declarative grammar.
- Markdown is listed as needing the escape hatch, since CommonMark is specified as a two-phase procedure.
- LaTeX is listed as best effort, in line with latexdiff's own stated limits.
- Other popular languages are listed last and with an honest note that mature tools exist. The tree-sitter bridge is raised as an option because bindings exist.
- The wider scope brings the library closer to `diff-protocol`'s own territory (a general protocol with an engine per format), which the pitch now says.
- Plain-text support would need word and sentence segmentation written for it, since no UAX #29 library was found.

### Revision 2 (no new searches)

Colin asked for the full ladder of semantic levels in the roadmap of every syntax, for free text, Markdown and LaTeX to be kept as simple as possible, and for a fallback to more primitive diffs. Three of the points above change with that. The findings of this survey do not.

- Markdown is no longer aimed at CommonMark conformance. The pitch now claims only the block types and formatting that are plainly visible, and reads anything else as plain text. The two-phase finding still explains why: it is the reason a conforming definition would be mostly hand-written code.
- LaTeX is no longer described as "best effort". The pitch now states which structure it claims (sectioning commands, environments by name, paragraphs, display math, one-argument formatting commands) and treats everything else as opaque. latexdiff's stated limits still stand behind that choice.
- Plain text no longer aims at UAX #29. The pitch proposes simple segmentation rules of its own, so the missing library no longer blocks anything.
- For the meaning of each level in Markdown, further sections of the CommonMark spec already saved for the extension were read: hard line breaks, lists and list markers, indented and fenced code blocks, setext headings, emphasis rules, and reference links with label matching. They show that some layout carries meaning in Markdown (two trailing spaces, four spaces of indentation, a blank line between list items), which is why the pitch lets a syntax definition decide what counts as layout.

### Revision 3 (no new searches)

Colin approved the pitch on 2026-12-18 and decided the two choices this survey fed: a library of its own, not a contribution to `diff-backend-lisp-source`, and a reader of our own. He also asked for an independent test suite with no dependencies, so the library's tests will not use cl-falsify. None of this changes a finding here. No search was run for existing dependency-free test harnesses, since the pitch plans a small one of its own.

## Limitations

- Metadata only. Code that never uses the searched words in names, descriptions, symbols or matched lines would be missed.
- GitHub repository search failed, so GitHub coverage rests on code search and the web.
- Depth of reading varied. What was read in each repository is stated in the tables. `resolve` and `stdiff` were read in part.
- GitLab, Codeberg and SourceHut were not searched directly.
- The closest prior art changed as recently as yesterday, so its gaps are true of the commits named here and may not last.
- Colin's report of his past searches was not checked.
- The extension is thinner than the first run. It read six more code bases and opened none of its GitHub code-search hits. Outside Common Lisp it looked at named, well-known tools and did not search for prose or Markdown merge tools systematically.
- Several sources of the extension are not the primary or final text: UAX #29 was a draft revision, TeX's category codes were checked on Wikibooks and Overleaf and not in the TeXbook, and the CommonMark spec was read from its GitHub source because spec.commonmark.org was refused.
- The two merge preprints were read as abstract pages only.
- Revision 2 ran no new searches. Whether an existing tool, in Common Lisp or outside it, already applies semantic levels to prose or markup (for example a LaTeX diff that follows a renamed label, or a Markdown diff that ignores the choice of emphasis character) was not surveyed. The meanings the pitch gives each level for LaTeX, other Lisp dialects and other languages are from memory.

## Verdict

Prior art found. Not novel by name; partly novel in function. The closest is `egao1980/diff-backend-lisp-source` with `diff-protocol`, which lacks alignment inside a form, formatting-insensitive comparison, merge below the level of a top-level form, and any semantic layer.

For the wider scope of revision 1: within Common Lisp, structural diff and merge of prose, Markdown, LaTeX and other Lisp dialects looks novel by this metadata survey, apart from one old prose diff. For other popular languages it is not novel: `resolve` does it in Common Lisp and mature tools do it elsewhere. A single definition language that carries both grammar and diff declarations was not found in Common Lisp. I hold the "novel" parts with moderate confidence only, given the method.

## Sources

- https://quickdocs.org/-/search (queries above)
- https://ultralisp.org/search/ (queries above)
- http://beta.quicklisp.org/dist/quicklisp/2026-11-29/releases.txt and the six archives named above
- https://github.com/michaelw/mw-diff-sexp
- https://github.com/egao1980/diff-protocol
- https://github.com/egao1980/diff-backend-lisp-source
- https://github.com/egao1980/lisp-source-protocol
- https://github.com/egao1980/revision-protocol
- https://github.com/GrammaTech/resolve
- https://github.com/chiku-samugari/stdiff
- https://github.com/jborkowski/macro-gym
- https://github.com/genworks/ingot
- https://www.cliki.net/mw-diff-sexp (search result)
- https://archive.fosdem.org/2021/schedule/event/sexpressiondiff/
- https://www.cs.cmu.edu/Groups/AI/lang/lisp/code/tools/src_cmp/0.html and its `mkant/` and `watt/` pages
- https://docs.rs/crate/difftastic/latest/source/README.md
- https://mergiraf.org/architecture.html and https://mergiraf.org/languages.html
- https://arxiv.org/abs/2202.05329
- https://semanticdiff.com/blog/semanticdiff-vs-difftastic
- https://www.martinfowler.com/bliki/SemanticDiff.html
- https://csaws.cs.technion.ac.il/~yahave/blog/semantic-diff.html

Added for the extension:

- The five further Quicklisp archives named above (monkeylib-prose-diff, plump-tex, esrap, 3bmd, parseq)
- https://github.com/garlic0x1/cl-treesitter
- https://tree-sitter.github.io/tree-sitter/creating-parsers/4-external-scanners.html
- Mergiraf's documentation page on adding a language, on mergiraf.org
- Common Lisp HyperSpec, `set-macro-character` (page `f_set_ma.htm` of the LispWorks copy)
- Overleaf, "Table of TeX category codes"; Wikibooks, "TeX/catcode"
- https://raw.githubusercontent.com/commonmark/commonmark-spec/master/spec.txt (CommonMark Spec 0.31.2; further sections of the same saved copy read for revision 2)
- Unicode Standard Annex #29, draft of revision 42, from unicode.org
- latexdiff manual page, version 1.4.0, as packaged in Arch Linux's texlive-doc
- https://arxiv.org/abs/2507.19687
- https://arxiv.org/abs/2608.11345

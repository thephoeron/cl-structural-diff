# Pitch: CL-STRUCTURAL-DIFF — structural diff, patch and (later) merge, for Lisp code first and then free text and other languages, with layered semantic comparison

Date: 2026-12-18, revised five times the same day · Status: **approved by Colin on 2026-12-18 (repository thephoeron/cl-structural-diff); pitch only, written on request. Revision 1 (Colin's request): renamed from CL-SEXP-DIFF to cl-structural-diff, and the roadmap extended to free text, other Lisp dialects and other popular languages through one syntax definition language with an escape hatch into Lisp code. Revision 2 (Colin's direction): the full ladder of semantic levels in the roadmap of every syntax; free text, Markdown and LaTeX kept to the structure plainly there; a fallback chain to more primitive diffs. Revision 3 (Colin's decisions): a library of its own, our own reader, and an independent test suite with full coverage and no dependencies. Revision 4 (Colin's request): HTML and CSS output added to the roadmap, after v0.2 and before the syntax definition language, and a meaningful rendering of every semantic level on every output target (section 4). Revision 5 (Colin's decision): v0.1 includes three-way merge and all output formats, HTML and CSS among them; the additional languages and semantic levels 2 to 5 are left to later versions (sections 4, 6 and 7). Novelty survey done and extended: prior art found, so not novel by name, partly novel in function. The closest is `egao1980/diff-backend-lisp-source` with `diff-protocol` (MIT, GitHub only, latest commits this month), which diffs and merges Common Lisp source at the level of top-level forms. It does not align the inside of a changed form, treats a reindent as a change, and has no layer above text equality. Also found: GrammaTech `resolve` (AGPL, 2022), `mw-diff-sexp` (2005), `stdiff` (2014), `vivid-diff` (in Quicklisp, for test output). The pitch is kept, per Colin's rule, and narrowed to what none of them does. For the added scope the survey found no CL library that diffs or merges Markdown, LaTeX or other Lisp dialects structurally, one old prose diff (`monkeylib-prose-diff`), and `resolve` again for other languages.**
Author: Claude (written on request, not by the scheduled run) · Orchestrator: "the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com>

## How this idea was chosen

Colin chose it. On 2026-12-18 he set the day's pitch (CL-SWIM) aside and asked for "a new pitch for that structural diffs idea from the candidate pool", and to "also look into 'Semantic diff' as a potential extension or roadmap feature-set". So this run generated no candidates, applied no variety rule and ranked nothing against the pool.

**Pool:** the idea is Open entry 30 in the project repo's `pool/candidates.md` (main at de7c414): "Structural diff and merge for Lisp code (developer tools): compares and merges s-expressions instead of lines, like difftastic or GumTree", added 2026-12-16 with novelty marked unchecked. It is not under Approved or Rejected. It first appeared as alternative 6 of 9 in the 2026-12-16 passkey pitch. By instruction this run changes neither the pool nor the repo.

**Revision 1.** After reading the first version Colin wrote: "Let's add additional roadmap items for structured diffs and merges over free text (such as plain text, comment text in source-code, markdown, LaTeX, etc.), and other languages, first other Lisp dialects, and then other popular languages. I expect these goals can all be achieved with a single structural diff syntax definition language for extending the library. Let's call the library cl-structural-diff to be more inclusive." Asked whether that language should be purely declarative or have an escape hatch into Lisp code, he chose the escape hatch. Section 8 and the plan carry the change. The first milestone is unchanged.

**Revision 2.** After reading revision 1 Colin wrote: "I want the full ladder for all syntaxes, included in the roadmap for each one. As for Free text, Markdown, and LaTeX, let's keep it as simple as possible, to blocks by block type, sentences, phrases, words, formatting, etc. We will use the structure and semantics that are plainly there, and not get hung up on the complications. We can fall back to more primitive diffs when a good structural or semantic diff fails." Sections 7 and 8, the assumptions and the plan carry the change. v0.1 and v0.2 are still unchanged.

**Revision 3, and approval.** After reading revision 2 Colin wrote: "Standalone and our own reader. But since we want to use this library as a dependency for a significant cl-falsify feature, let’s implement full coverage self-tests for the test suite. With those, the pitch is approved." Two minutes later he clarified: "I meant the test suite should be independent, dependency-free." Section 9 is new and carries the test requirement. The assumptions, the plan and the fold-in verdict record the two decisions.

**Revision 5.** After the first milestone was built, and asked what v0.1 should include, Colin wrote: "I want v0.1 to include merge and all output formats. We can leave the additional languages and semantic ladder levels to future versions in the roadmap." Until then v0.1 stopped at the git external diff, merge was v0.2 together with semantic level 2, and HTML and CSS came after that. Sections 4, 6 and 7, the out-of-scope list, the assumptions and the build plan carry the change. I had recommended merge as v0.2 (section 6). He decided otherwise, and that reasoning is kept there for the record. (Revision 4 is recorded in section 4.)

**Against the decision criteria** (`method/criteria.md`: novelty, gap filled, usefulness, fit), for the record and not as a ranking:

- Novelty: partial. Prior art exists; see the status line.
- Gap filled: large inside a form, where nothing found does alignment, and for everything above text equality.
- Usefulness: high. Every Lisp code review reads line diffs of tree-shaped code.
- Fit: high. cl-falsify has a postponed feature that needs exactly this engine.
- For the scope added in revision 1: novelty is high inside Common Lisp for prose, Markdown, LaTeX and other Lisp dialects, and low for other popular languages, where mature tools exist outside Common Lisp and `resolve` exists inside it. Usefulness is high for prose and comments. Fit is unchanged.

## Earlier documents read for the novelty check

- All 15 pitches in `claude/pitches/` (from `2026-11-27-api-ledger.md` to `2026-12-18-swim.md`) and all 13 earlier surveys in `claude/surveys/`, plus the READMEs of cl-assay, cl-failpoints, cl-falsify (and its CHANGELOG), cl-feature-matrix, cl-interleave and cl-residue and the cl-api-ledger v2 spec. **A helper pass read these in full and reported back. I worked from its report and read only the head of today's CL-SWIM pitch and survey myself.**
- Read by me in full: `pitch-run.md`, and from the project repo `method/criteria.md`, `pitches/approved.md`, `pitches/rejected.md` and `pool/candidates.md`.

**What they rule out:** nothing. The only earlier mention of the idea is the line in the passkey pitch. No earlier document mentions tree edit distance, edit scripts, three-way merge of code, alpha-equivalence, comparing expansions or patching source.

**What they add:**

- **cl-falsify's "change isolation" is waiting for this, though not for this alone.** Its README says the feature also "needs child-image runs", which are on cl-falsify's own roadmap (checked for revision 3). Its pitch and README describe a postponed feature after Zeller's "Yesterday, my program worked. Today, it does not. Why?" (ESEC/FSE 1999, cited there): given two versions of a file, diff them "by top-level form and then by subform" and find the smallest set of changes that causes a failure. That needs a diff whose edits can be applied in subsets. cl-falsify already has pieces that would help here: a source reader that tracks `in-package`, and `define-evaluated-positions` tables that say which subforms of a form are code.
- cl-api-ledger compares default-initarg values "as printed forms", so a harmless rewrite is still reported.
- cl-residue describes a changed value in one line and has no structural view inside it.
- cl-assay's survey counted 139 projects that keep `macroexpand-1` snapshots in tests, an audience for readable expansion diffs.
- cl-feature-matrix already reads source with Eclector without loading it and records `#+` and `#-` sites.

## The gap

Lisp code is a tree, and the tools that compare it treat it as lines or as flat text. Wrap one form in a `let` and reindent, and a line diff marks every line. Common Lisp has pieces of an answer, but each stops short (details in the survey):

- **In Quicklisp:** text and sequence diffs (`diff`, `cl-difflib`), a CLOS object diff (`clos-diff`, GPL) and `vivid-diff`, which marks mismatches between two objects for coloured test output. `vivid-diff` compares lists position by position, so one inserted element marks everything after it. It has no edit script and no patch.
- **`mw-diff-sexp`** (Michael Weber, 2005, 211 lines): the classic. A Levenshtein-like edit distance over in-memory proper lists that returns one merged tree with `#+new` and `#-new` markers. No source text or comments, no edit script as data, no patch, no moves, no tests. Its own TODO lists moved subtrees and a better algorithm.
- **`diff-protocol` and `diff-backend-lisp-source`** (Nikolai Matiushev, 2026): the serious recent work. Diffs are values that can be applied, inverted, composed and merged three ways, and the Lisp source engine reads a lossless syntax tree without evaluating anything. But the source engine works at the level of top-level forms. Inside a form it descends only when both sides have the same node kind, the same child count and identical whitespace and comments between children. Add one argument to a call and the whole enclosing form is a single "modify". Its generic s-expression engine diffs lists by index. Equality is text equality.
- **GrammaTech `resolve`** (2022): tree diff and merge over tree-sitter trees, large and capable, but under the GNU Affero GPL, tied to a heavy stack, and aimed at C-family languages and Python.
- **Outside CL:** difftastic displays structural diffs well, but its README says it produces no patches, does no merging and always treats order as significant. Mergiraf merges syntax trees for 30 languages, none of them a Lisp.

So what is missing in Common Lisp, as far as this survey could see, is one library that:

1. aligns the children of a changed form, so one inserted argument is one insertion;
2. returns an edit script as data that can be applied, inverted and applied in subsets;
3. works on both in-memory forms and source text with comments kept;
4. ignores formatting unless asked not to;
5. recognises moved, wrapped and unwrapped subtrees;
6. offers comparison above the level of tokens (the "semantic" layers below);
7. is portable, MIT-licensed and installable.

Revision 1 adds an eighth: it can be taught a new syntax without changing the core, so the same diff and merge reach comments, prose, Markdown, LaTeX and other languages. In Common Lisp only `resolve` reaches other languages, through tree-sitter, and nothing found reaches prose structurally except the 2010 `monkeylib-prose-diff`.

## The idea

A portable library with a small core and optional layers. The core diffs trees and knows nothing about Lisp. A source front end makes trees out of Lisp text without evaluating it. Everything "semantic" is a named layer on top. After the first milestones, a syntax definition language lets the same core diff and merge free text, other Lisp dialects and other languages (section 8).

### 1. One tree model, two front ends

The core works on a node protocol: kind, label, ordered children, and optionally a source range and the trivia (whitespace and comments) around the node.

- **In-memory front end.** Conses (dotted lists included), vectors, strings and atoms become nodes. Other objects are leaves compared by a caller-supplied test, with a generic function to open up a class if wanted. This is what a test framework or cl-residue would call.
- **Source front end.** Reads a file or string into a lossless tree: comments and whitespace kept, both branches of `#+` and `#-` kept, `#.` never evaluated, symbols never interned (tokens stay tokens), and unknown reader macros kept as opaque text. Writing the tree back gives the original text exactly. That round trip is a tested invariant.

Which reader to use was an open decision until revision 3, when Colin chose our own (Assumption 5). The candidates were a small reader of our own, `rewrite-cl` (MIT, in Quicklisp, depends only on alexandria), Eclector, or the reader cl-feature-matrix already has. Revision 1 moves my lean toward our own (Assumption 5).

The front-end protocol is the extension point. The syntax definitions of section 8 produce the same nodes, so v0.1 must not let anything Lisp-specific into the core.

### 2. Matching

Matching decides which node in the old tree corresponds to which node in the new one. It runs in three passes, after GumTree's scheme (cited from memory) with Lisp-specific first and last steps:

1. **Top-level forms by key.** `defun foo`, `defmethod m :around (c t)` and so on, with any reader-conditional guard as part of the key. Leftovers are paired by content. `diff-backend-lisp-source` does this already and it is the right first step.
2. **Identical subtrees, largest first.** Every subtree gets a hash of its content with formatting left out. Equal hashes match wherever the subtrees sit, which finds unchanged code cheaply and finds moves, wraps and unwraps for free.
3. **Child alignment.** Inside each matched pair, the two child lists are aligned as sequences (longest common subsequence over the child hashes, anchored on the matches from pass 2). Children that line up but differ are paired by similarity and the process recurses. Exact tree edit distance (Zhang–Shasha, from memory) is used only on small subtrees under a node budget, and the fallback over budget is "replace".

Output is deterministic. Ties are broken by position, never by hash value, so every implementation gives the same diff.

### 3. The edit script

A diff is a list of edits: insert, delete, replace, move. Each is addressed by a path (file, top-level form key, child indexes), the same addressing the withdrawn mutation pitch used. Wrap and unwrap are shown as such but stored as an insert plus a move.

- `diff`, `apply-edits`, `invert`, `similarity`, `equivalent-p`.
- Scripts print and read back as plain s-expressions.
- **Edits are independent where they can be.** Applying any subset of a script whose edits don't overlap gives a well-formed tree. Change isolation needs this, and so does merge.

### 4. Rendering

- A marker tree in the style of `mw-diff-sexp`, for the REPL and for tests.
- A text view for source: the original text with changed ranges marked, inline or side by side, with optional ANSI colour.
- Ranges as data (line and column), for editors.
- A small command that git can call as an external diff.
- **Added in revision 4, and part of v0.1 since revision 5:** HTML with CSS. A diff as a whole page or as a fragment to embed, inline or side by side, with a default stylesheet and documented class names so that the output can be restyled. All compared text is escaped.

**Revision 4: every level on every output target.** Colin asked for HTML and CSS output "before the milestones for additional syntax definitions", and for "meaningful renderings of semantic diffs at each ladder level too, for all output targets". Three readings of mine, all open to correction:

- **"All output targets" is four:** the marker tree, the text view (plain or with ANSI colour; the git command prints it), the ranges as data, and HTML with CSS. I don't count conflict markers written into a merged file, or an HTML switch on the git command.
- **"Meaningful" means a level's finding is shown as what it is.** A rename shows as one rename and not as a scatter of replacements. What a level set aside as equal can be shown on request, as a kind of its own, and never mixed in with real changes. Every rendering names the definition and the level it compared at.
- **Each level gets its rendering when the level is built.** As revision 4 stood, levels 1 and 2 for Common Lisp were the only ones that existed at the place Colin chose for HTML and CSS, and levels 3 to 5, and every other syntax, came later. So his ordering and "each ladder level" can't both be met inside one milestone. The plan meets them with two rules: a level isn't finished for a syntax until every output target shows it, and an output target isn't finished until it shows every level built by then.

**Revision 5: all output formats in v0.1.** Colin decided that v0.1 includes "all output formats". I read that as the same four targets, so the HTML and CSS milestone moves into v0.1. Level 1 for Common Lisp is then the only level v0.1 has to show. Level 2 gets its rendering like levels 3 to 5, when it is built. The two rules stand unchanged.

What each level shows, on every target:

| Level | What a rendering shows |
| --- | --- |
| 1. Layout | Real changes only, with a move, a wrap and an unwrap shown as such. On request, the layout-only differences as a kind of their own. |
| 2. Spelling | As level 1. On request, each respelling set aside. The feature set in use is named, and the `#+` or `#-` branch it leaves out shows as inactive. |
| 3. Binding | A consistent rename as one change: its scope marked, every occurrence tied to it, the old and new names given once. Where the level makes no claim, the plain changes with the reason. |
| 4. Unit summary | One line per definition or unit saying what changed (lambda list, docstring or body; a section; an environment), leading to the changes under it. A top-level rename with its call sites as one change. |
| 5. Expansion or rendering | Which regions differ in source and are equal only once expanded or rendered, as a kind of their own, with the program that expanded or rendered them named. |

How each target shows it:

- **Marker tree:** a marker of its own for each kind of change, and a head form naming the definition and the level. It renders source diffs too, with trivia left out unless asked for, so that it can show every level.
- **Text view:** marks on the original text, plain or in ANSI colour, with a summary line, a tag on each hunk, and a rename or a unit summary as a line above the changes it covers.
- **Ranges as data:** every range with its kind, level, group and record.
- **HTML with CSS:** an element per change with classes for its kind and level, links between the two ends of a move and between the occurrences of one rename, and unit summaries as headings over their changes.

All four are built from one description of a diff, so a new level or a new target is added in one place. Where a level does not apply to a syntax (section 8), there is nothing to show and no rendering is invented. One word is used in two senses here: level 5's "rendering" is a document's rendered output, and everywhere else in this section it means showing a diff.

### 5. Patching source

Applying a script to a source tree and writing it back changes only the touched ranges. Untouched code keeps its formatting and comments byte for byte.

### 6. Three-way merge: part of v0.1, by Colin's decision

**Decided by Colin in revision 5: v0.1 includes merge.** I had recommended building merge as v0.2, and what follows is that reasoning as it stood, kept for the record. Two of its points still bear on the order of work inside v0.1. Merge is only as good as matching, so the merge milestone comes after the source diff and the git external diff, when the matcher has met real diffs. And the choice between the two merge designs below now has to be made before v0.1, not after it.

**Recommendation as it stood: design v0.1 so that merge is possible, and build merge as v0.2.** Reasons:

- **Merge is only as good as matching.** Mergiraf's architecture page says, as I read it, that a false match between the two sides can badly distort a merge, and that it matches more strictly there for that reason. The matcher should be exercised by real diffs before a merge trusts it.
- **Merge brings its own machinery**: conflicts as data, conflict rendering in source that keeps formatting, a text fallback for parts that won't parse or exceed the budget, and a git merge driver. Each is real work, and none is needed to diff.
- **Form-level merge already exists** in `diff-backend-lisp-source`. The merge worth adding is the one inside a form (two people edit different arguments of the same call), which is the hard case and depends on passes 2 and 3 being right.
- **The first in-house user doesn't need it.** Change isolation needs diff, apply and subsets.
- **Nothing is lost by waiting**, as long as v0.1 keeps edits independent and addressed against the base tree. Two scripts from one base then merge by taking the edits that don't overlap and reporting the ones that do.

For the merge I lean toward a recursive three-way merge of child sequences over matched nodes, with conflicts offered through restarts and a text fallback. The alternative is Spork's encoding (arXiv 2202.05329, which Mergiraf follows). That choice can wait for the merge milestone, which since revision 5 is inside v0.1. I was fairly confident in "second milestone", which Colin has now decided against, and I'm less sure which merge design is better.

### 7. Semantic diff: a ladder of levels on the roadmap

Colin didn't define "semantic diff", and the term is used in at least three ways. Martin Fowler (2004) means a diff that understands "the purpose of the change", such as recognising a refactoring. SemanticDiff's makers (2024) mean ignoring changes that don't alter logic, plus moves and grouped renames. Partush and Yahav (OOPSLA 2014) mean the inputs on which two versions behave differently. **What follows is my reading, not Colin's definition:** each meaning is a different equivalence, and they form a ladder. Each level is a named layer that normalises or relates trees before matching, so the levels are extensions and not rewrites.

| Level | Treats as equal | Needs | Proposed |
| --- | --- | --- | --- |
| 1. Layout | whitespace, line breaks, optionally comments | nothing | v0.1, the default |
| 2. Reader | `'x` and `(quote x)`, `#'f` and `(function f)`, `FOO` and `foo`, `#x10` and `16`; `#+`/`#-` resolved against a named feature set; `cl:car` and `car` where the package context says so | standard readtable assumed; package context from `in-package` and `defpackage` forms read as data | after v0.1 |
| 3. Binding | consistent renaming of local variables and local functions, reported as one "rename x to y in this scope" | tables of which positions bind and which are evaluated, for standard operators, extensible by the user | after v0.1 |
| 4. Definition | a summary per definition (lambda list changed, docstring changed, body changed); a top-level rename with its call sites in the file reported as one change | levels 1 to 3 | after v0.1 |
| 5. Expansion | forms whose macroexpansions are equal up to gensym names | **loading the code**, an implementation's `macroexpand-all`; so a separate optional system | later, opt-in |
| 6. Behaviour | forms that compute the same thing | undecidable in general | out of scope |

The rule I'd hold to: **levels 1 to 4 never evaluate code and never call two things equal without saying under which assumption.** Level 3 is sound only where the library knows how an operator treats its arguments. `(let ((x 1)) (frob x))` is safe to rename only if `frob` is a function, or a macro that doesn't look at the name. For unknown operators the default is to make no claim, with a stated option to assume they are functions. I'm unsure how useful level 3 is under the strict default, since most real code calls macros the tables won't know. That needs a measurement on real code before it is promised.

Level 6 has a practical stand-in that already exists in-house: a cl-falsify property that the old and new function agree on generated inputs. That is a test recipe, not a diff feature.

So the recommendation is: **put the hook for levels in v0.1, ship level 1 with it, and schedule 2, 3 and 4 as the roadmap. Level 5 is an optional system. Level 6 is declined.** Level 2 with a feature set gives something no tool found offers: the diff as one implementation's reader sees it.

**Revision 5: the levels come after v0.1.** Colin left "semantic ladder levels" to future versions. I read that as levels 2 to 5. Level 1 stays in v0.1 with the hook, because the source diff rests on it: without it a reindented form would show as a change, which is the first thing this pitch promises not to do. Level 2, which I had placed in v0.2, joins levels 3 to 5 on the roadmap, and no version after v0.1 has a number now. If he meant level 1 as well, that is a larger change and his to say.

**Revision 2: the ladder for every syntax.** Colin asked for "the full ladder for all syntaxes, included in the roadmap for each one". Two readings of mine, both open to correction:

- I take this as accepting the ladder as the working meaning of "semantic diff".
- I read "full" as levels 1 to 5, every level this pitch accepts. Level 6 stays declined for every syntax.

Outside Lisp the levels need wider names. Level 2 is *spelling*: different ways to write the same token or construct. Level 4 is a summary per *unit*: a section, an environment, a function. Level 5 is *expansion or rendering*. Section 8 says what each level means for each syntax, and says so plainly where one does not apply.

### 8. One syntax definition language, and what it reaches (revision 1)

Colin's request: diff and merge over free text (plain text, comment text in source code, Markdown, LaTeX), then other Lisp dialects, then other popular languages, all through "a single structural diff syntax definition language for extending the library".

**Premise check first. The premise holds in part.** One language can declare what the diff needs to know about a syntax. It cannot, as a purely declarative grammar, parse every syntax on the list. Each point below was checked at its source on 2026-12-18 unless marked.

| Premise (Colin's, or inferred from his request) | Status | Basis |
| --- | --- | --- |
| A grammar formalism alone covers popular languages | Disputed | tree-sitter's documentation says some tokens are "impossible or inconvenient to describe with a regular expression" and gives Python indentation, Bash and Ruby heredocs and Ruby percent strings as examples. Those are handled by external scanners written in C. |
| Common Lisp source has a fixed syntax | Disputed | The HyperSpec page for `set-macro-character` says it makes a character a macro character with a reader macro function and that "the readtable is modified". A file can change its own syntax while it is read. That the reader then calls the function is from the reader algorithm, cited from memory. |
| LaTeX has a fixed syntax | Disputed | TeX assigns each character a category code and a document can reassign them (`\catcode`). Checked on Wikibooks and Overleaf's table of the 16 codes. The TeXbook and TeX by Topic were not opened. latexdiff's own manual says its algorithm "has no detailed knowledge of LaTeX". |
| Markdown is defined by a grammar | Disputed, more strongly than I expected | The CommonMark spec (0.31.2) describes "a parsing strategy" in two phases: a line-by-line pass that builds block structure, then inline parsing that depends on link definitions collected from the whole document. I found no formal grammar for the language in the spec. |
| Free text has structure a definition can state | Verified in part | Prose has segmentation, not grammar. Unicode's UAX #29 specifies default word and sentence boundaries, says plain text gives "inadequate information" for good sentence boundaries, and expects tailoring. I read a draft of revision 42, not the final annex. |
| Comment text can be diffed as prose inside code | Verified as a known technique | Mergiraf's per-language profiles have "injections" for one language embedded in another. |
| Merge can be generic across syntaxes | Supported, not settled | Mergiraf configures each language with a thin profile (commutative parents, signatures). The LastMerge preprint (arXiv 2507.19687, one version, no journal reference seen) reports "no evidence that generic structured merge significantly impacts merge accuracy" against Java-specific tools. One preprint on one language. |
| Other Lisp dialects are close to Common Lisp | Unverified | Likely true of the list structure. The differences I'd expect (Clojure's `[]`, `{}`, `#_` and metadata; Emacs Lisp's `?a` characters; Scheme's `#;` datum comments) are from memory. |

**So the design Colin chose is the one I'd recommend: one definition language with an escape hatch into Lisp code.** A purely declarative language would cover plain text, the regular data formats and most of the other Lisp dialects. It would not cover Common Lisp itself, Markdown, LaTeX or the indentation-sensitive languages.

**Revision 2 changes the aim for text, not these facts.** Colin's direction is to use "the structure and semantics that are plainly there" and fall back when that fails. So the Markdown and LaTeX definitions no longer try to follow CommonMark or TeX. They recognise the structure a reader can see and hand everything else to a more primitive diff. That removes most of the need for the escape hatch in those two definitions, though not in Common Lisp's.

**What a syntax definition holds**

1. **Lexical rules.** The tokens, and which of them are trivia (whitespace, comments).
2. **Structure rules.** How tokens nest into nodes of the tree model, written as s-expressions in the style of a parsing expression grammar. Every node records its source range. For text formats the language needs three line-oriented forms as well: a block recognised by its line prefix, a block held together by indentation, and a block closed by a delimiter that matches its opener.
3. **Diff-facing declarations.** These are the part that no parser generator has, and the reason for a language of our own:
   - which node kinds are atomic (compared whole, never opened);
   - which children have a key (what makes two definitions "the same one");
   - which parents are unordered, and the signature of their children, for merge (an import list, the `:export` clause of a `defpackage`);
   - embedded syntaxes: a comment's text is prose, a docstring is prose or Markdown, a fenced block in Markdown is the language its tag names;
   - the tables for every semantic level of section 7 that applies to the syntax: which whitespace is layout and which carries meaning (level 1), equivalent spellings (level 2), what binds a name and where it is used (level 3), what counts as a unit (level 4);
   - the fallback: which more primitive definition reads a region this one can't (revision 2, below).
4. **The escape hatch.** Any lexical or structure rule may be a Lisp function with a fixed contract: given the input, a position and the definition's state, return a node and a new position, or fail. It must not evaluate the text it reads. Common Lisp's dispatch macros, Markdown's block pass and Python-style indentation would be written this way.

Three rules hold for every definition:

- **Round trip.** Reading and writing back gives the original text exactly. The library ships this check as a plain function that any definition can be run through, from any test framework or none (revision 3: it was a cl-falsify property before).
- **Never fail on bad input.** A region the definition can't parse is handed to the definition's fallback and diffed more primitively. The fallback chain below says how.
- **A definition is code.** Because of the escape hatch, loading a syntax definition is loading a program. Definitions come from systems the user installs, never from the files being compared.

**Roadmap items, in Colin's order, each with merge**

Since revision 2 every item has the same shape: first the structure with level 1 and merge, then levels 2, 3 and 4 as later steps of the same item, then level 5 where it applies, as an optional system. The table after the list says what each level means for each syntax.

- **B1. The definition language.** Proof of the design: the Common Lisp reader of v0.1 re-expressed as the first definition, giving the same trees over the test corpus. Merge needs nothing new, since it works on node trees. I'd design B1 against three syntaxes at once (Common Lisp, plain text, Markdown), even though they are delivered in order, so that the language isn't shaped by Lisp alone. It carries the per-level tables and the fallback declaration from the start, because every later item needs both.
- **B2. Free text, kept simple** (revision 2). Colin's list: "blocks by block type, sentences, phrases, words, formatting". Plain text, Markdown and LaTeX share one prose model and differ only in their blocks and their formatting marks.
  - *The prose model.* Block, sentence, phrase, word, with formatting as spans around words.
    - A sentence ends at `.`, `!` or `?` followed by a space and a capital letter or an opening quote, or at the end of its block. A short, replaceable list of abbreviations stops false ends.
    - A phrase is the span between punctuation marks inside a sentence (comma, semicolon, colon, dash), with bracketed and quoted spans nested inside. **This is my reading of "phrases".** Grammatical phrases would need a parser for the human language, which is not "plainly there".
    - A word is a run of letters and digits, with inner apostrophes and hyphens. Punctuation marks are tokens of their own.
    - These rules do not aim at UAX #29 conformance. Each segmenter is a replaceable function, so a stricter one can be added later. Languages written without spaces get the hook only.
    - **A wrong boundary makes a diff less tidy, never wrong.** Whatever the segmentation, the edit script still turns the old text into the new text exactly, and the round trip still holds. That is what makes the simple rules safe.
  - *Plain text.* Blocks are paragraphs separated by blank lines. A reflowed paragraph is no change. A moved paragraph is a move. Two people editing different sentences of one paragraph merge cleanly, which a line merge can't do once the paragraph is rewrapped.
  - *Comments and docstrings.* An embedded-syntax declaration on the Common Lisp definition. Comment leaders are trivia, so a rewrapped comment block is no change and an edited sentence shows as one.
  - *Markdown.* Blocks by type, recognised from the marker a reader sees: heading, paragraph, list and list item, block quote, fenced code, indented code, thematic break, table row, link definition. Formatting spans: emphasis, strong, code span, link, image. Fenced code goes to whichever definition is installed for its language. There is no aim at CommonMark conformance. What the simple rules can't place (lazy continuation lines, HTML blocks, ambiguous nesting) is read as a plain-text block.
  - *LaTeX.* Blocks by type: sectioning commands, environments by name, paragraphs separated by blank lines, display math. Inside text: sentences, phrases and words, with a command that takes one braced argument in running text (`\emph{…}`, `\textbf{…}`) as a formatting span. Inline math and unknown commands are atoms. Comments are trivia. Definitions, category code changes, conditionals and `\input` are not followed. Verbatim-like environments are opaque. This replaces the "best effort" wording of revision 1: the definition claims only the plain structure, and a region that doesn't fit falls back. latexdiff takes much the same stance, and its manual lists problems with math, tables and citations. What we'd add is structure (a moved section, an environment as a unit), an edit script, the levels below and merge.
- **B3. Other Lisp dialects.** Scheme, Emacs Lisp and Clojure with EDN, in the order Colin picks. Each should be a short definition, mostly declarative. Levels 2 to 4 need a table per dialect and are steps of this item since revision 2.
- **B4. Other popular languages.** Each language gets the levels that apply to it, as steps of its own sub-item. Two routes, which can coexist because both feed the same declarations:
  - *Native definitions* in our language. Portable, no C, full control. Each mainstream language is a large grammar. I'd start with regular data formats (JSON, TOML) and one mainstream language of Colin's choice.
  - *An optional bridge system* that turns tree-sitter parse trees into our nodes through CFFI bindings (`garlic0x1/cl-treesitter` exists, on GitHub and Ultralisp, not in Quicklisp). A definition is then only the diff-facing declarations, as in Mergiraf. The cost is C libraries per language and no promise of all seven Lisps. This is an option I'm raising, not something Colin asked for.

**A real objection to B4, stated once.** For popular languages the field is mature outside Common Lisp: difftastic for display, Mergiraf and its relatives for merge, and GrammaTech `resolve` in Common Lisp itself. I see no reason to expect this library to diff or merge Java or Python better than the tools built for them. The case for B4 is uniformity: one edit-script format and one API across code, prose and mixed documents (a README with code blocks, a literate program, docstrings). If that isn't worth the grammar work to Colin, B4 can stay last and optional without weakening B1 to B3.

**Where "each with merge" needs care.** The merge engine is generic. Each syntax still needs its unordered parents and signatures declared, and a way to write a conflict into the file. Text conflict markers work in any text file. Where exactly they go inside a sentence or a nested form is a per-syntax choice.

**The ladder for every syntax** (revision 2)

What each level means per syntax. A cell that says "does not apply" is a level I could find no honest meaning for, and the reason follows the table. The Markdown cells were checked against the CommonMark spec today. The LaTeX, Lisp dialect and other-language cells are from memory and need checking when each item is planned.

| Syntax | 1 Layout | 2 Spelling | 3 Binding | 4 Unit summary | 5 Expansion or rendering |
| --- | --- | --- | --- | --- | --- |
| Common Lisp | as in section 7 | as in section 7 | as in section 7 | per definition | macroexpansion; optional system that loads code |
| Plain text; comments and docstrings | rewrapping, runs of spaces, trailing space | Unicode normal form; straight and curly quotes; hyphen and dash; letter case, each opt-in | **does not apply** to prose itself; in comments and docstrings, a mention of a name the code renames joins that rename | per paragraph: moved, edited; one term replaced throughout is reported once, with no claim of equality | **does not apply**: nothing expands |
| Markdown | rewrapping, except whitespace that carries meaning (below) | `*` and `_` emphasis around whole words (the spec treats them differently inside a word); the bullet character of a whole list; `#` and underlined headings at levels 1 and 2; backtick and tilde fences; the numbers of an ordered list after the first; an inline link and a reference link to the same place | link labels and their definitions, which the spec matches without regard to case | per section: heading, level, body, position | the same output from a renderer the user names; optional, external |
| LaTeX | line breaks inside a paragraph, spaces after a command name, comments | a short table, each entry opt-in, such as `\(…\)` and `$…$` | `\label` with the `\ref` family; `\bibitem` with `\cite`; a `\newcommand` name with its uses; all within the files compared | per section and per environment | needs a TeX engine, which runs code; optional, external |
| Other Lisp dialects | yes | a table per dialect (`'x` and `(quote x)` and its kin) | the dialect's binding forms, under the same rule on unknown macros as Common Lisp | per definition | needs the dialect's own implementation; optional, external |
| Other popular languages | per language; in some, indentation is structure and not layout | literal spellings, quote styles, redundant parentheses | local names, by the language's scope rules | per function, class or method | only where the language has macros or a preprocessor; elsewhere does not apply |
| Data formats (JSON, TOML) | yes | number and string spellings; key order, through unordered parents | does not apply, except where a format has anchors and references | per key path | does not apply |

Three points on this table:

- **Why level 3 does not apply to plain prose.** Level 3 calls two texts equal when a name is renamed consistently inside the scope that binds it. Prose does have binding in the linguist's sense (pronouns and their antecedents, a defined term and its later uses), but nothing in plain text marks a binder or a scope. Finding them needs analysis of the human language, which is outside "plainly there". And replacing one name by another throughout a text changes what it says, so there is no equality to claim. The useful remainder, reporting one consistent replacement as one change, sits at level 4 without an equality claim. Markdown and LaTeX are different because they have real labels: there the level is sound.
- **Simple structure is safe. Simple equality is not.** "Not get hung up on the complications" works for structure, because a wrong guess only makes a diff less tidy. It does not work for a level's claim that two texts are equal, because a merge acts on that claim. The CommonMark spec gives three cases where whitespace carries meaning: a line ending "preceded by two or more spaces" is a hard line break, a blank line between list items makes the list loose and changes its output, and "four or more spaces of indentation" make a code block. It also says "changing the bullet or ordered list delimiter starts a new list", so a bullet character is an equal spelling only when the whole list changes it. So each definition lists the cases it knows, and whatever it does not understand counts as a real change. That keeps the simple approach and costs only some missed equalities.
- **Level 5 needs outside programs for everything but Common Lisp.** I list it for every syntax where it has a meaning, as Colin asked, but always as an optional system, since it runs a renderer, a TeX engine or another language's implementation.

**The fallback chain** (revision 2)

Colin: "We can fall back to more primitive diffs when a good structural or semantic diff fails." The design I propose, not yet prototyped:

- **The chain is made of syntax definitions.** Every definition names a more primitive one. Markdown and LaTeX fall back to plain text, and plain text to lines. Comments fall back to plain text. Common Lisp and other code fall back to tokens, then lines. `lines` and `tokens` are built in. A fallback is one more definition producing nodes, so edit scripts, patching and merge work on its output unchanged.
- **Fallback is per region, not per file.** One table the Markdown definition can't read does not cost the rest of the document its structure.
- **"Fails" means one of five things, each detected mechanically:**
  1. *Unparsed.* The definition can't read the region.
  2. *Round trip broken.* The region's tree does not write back to the exact text. This is checked on every read.
  3. *Over budget.* Matching the region would pass its node budget.
  4. *No better than primitive.* The structural result for a region changes at least as much text as the primitive diff of the same region. Then the primitive one is kept, so a result is never worse than a line diff by that measure. The measure will need tuning on real documents.
  5. *Level not claimable.* An assumption of a semantic level isn't met in a region, such as an unknown operator at level 3 or whitespace that might carry meaning at level 1. The region is compared one level down.
- **How a user tells which level produced a result.** Every edit, and every region reported as equal, carries a record of the definition used, the granularity (block, sentence, phrase, word, token or line), the semantic level, and the reason if there was a fallback. It is visible three ways:
  - as data on the edit script;
  - in rendered output, as a summary line (for example "3 regions fell back: 2 unparsed, 1 over budget") and an optional tag on each hunk;
  - as a condition signalled at each fallback (working name `diff-fallback`, not an error), which a caller can log, refuse, or answer through a restart that picks another definition. A strict mode makes any fallback an error.
- **In a merge, both sides of a region use the same definition.** If either side falls back, both do. The last step of the chain is the ordinary line-based three-way merge of that region. Mergiraf also falls back to line merging.

**Novelty of the added scope** (details in the survey): inside Common Lisp I found no structural diff or merge for Markdown, LaTeX or other Lisp dialects, one prose diff from 2010 (`monkeylib-prose-diff`, HTML output, described by its README as work in progress), and no UAX #29 segmentation library. Outside Common Lisp I found no tool that joins sentence-level prose structure to code structure in one diff, but I looked less widely there and am not confident none exists. Since revision 2 the plan no longer needs a UAX #29 library, so that gap no longer matters to it. Revision 2 ran no new searches.

### 9. Tests: an independent suite with no dependencies (revision 3)

Colin's requirement: "let’s implement full coverage self-tests for the test suite", and then, to clarify: "I meant the test suite should be independent, dependency-free." His reason is that cl-falsify is to depend on this library for a significant feature.

**What the requirement fixes.** I checked two things for this revision.

- *There would have been no load cycle either way.* In ASDF a test system is a system of its own, so `cl-structural-diff/tests` could depend on cl-falsify while cl-falsify depends on `cl-structural-diff`. I tried that shape with two toy systems on SBCL 2.6.11 with ASDF 3.3.1, and it loaded and ran with no circular-dependency error. I did not try other implementations or a Quicklisp dist build.
- *The real problem is trust, and the requirement removes it.* With cl-falsify in the tests, the test framework would load the very code under test. A bug in this library could then bend the tool that judges it, and a broken build of this library could stop its own tests from loading. A suite that needs nothing but the library has neither problem.

So I think the decision is right, for a reason slightly different from a load cycle.

**What "dependency-free" is taken to mean** (my reading, open to correction):

- `cl-structural-diff/tests` depends on `cl-structural-diff` and on nothing else: no cl-falsify, no other test framework, no utility library.
- The same holds for the tests of every syntax definition. An optional system that itself needs an outside library (the tree-sitter bridge, or `cl-unicode` if that is chosen) has tests that need that library and nothing more.
- ASDF loads the systems, as it does for any library. I count ASDF and the UIOP that ships with it as the build tool and not as a dependency, and would use UIOP only in the runner script, to exit with a status code. Say so if you count it otherwise.
- cl-falsify today depends on alexandria, closer-mop and uiop and has no link to this library (its system definition, read today). Once it adopts this library the dependency runs one way, from cl-falsify to here.

**The harness.** A small one in plain ANSI Common Lisp, inside the test system. cl-falsify's own bootstrap harness, which I read today, is the model for its size and shape, not a source of code.

- Named groups of checks. An error escaping a group counts as one failed check, so a broken group can't hide the others.
- Seeded trials for the properties this pitch names. The standard gives no portable way to seed `random` from a number, so the harness carries a small generator of its own in integer arithmetic. Every trial records its seed, and a failing trial replays from it on any implementation.
- Generators for trees, for edits and for source text. Trials run from small sizes upward, so the first failure found is a small one. There is no shrinker at first.
- Failures are printed plainly. The harness never uses this library's own diff to show a failure, because a diff bug could then hide itself.
- A runner that exits non-zero on failure, for CI.
- **The harness is tested before anything relies on it:** a false check is reported as failed, an escaping error is caught and counted, a seed replays the same trial, and the exit status follows the result. This is the one sense in which the suite tests itself.

**What "full coverage" is taken to mean** (my proposal, each part open to correction). It follows the standard Colin set for his public libraries on 2026-12-14, without the parts that are cl-falsify's own tools:

1. *Every exported symbol has a test.* A check walks the package's external symbols against the suite's own table, so a new export without a test fails the suite.
2. *Branch coverage is measured on SBCL with sb-cover.* sb-cover ships with SBCL as a contrib module, so it is part of the Lisp and not a library dependency. A separate coverage script uses it. The test system does not load it and runs without it on the other six Lisps. Every branch is reached, or listed with the reason.
3. *Each test is shown able to fail.* I'd keep the deliberate-break checks and make them rerunnable: a table of breaks, each naming the checks that must then fail, applied one at a time in a fresh image by a script in plain Common Lisp. A break that no check catches is a hole in the suite.
4. *The helpers count as code.* The generators and the harness are covered too, so no dead generator branch hides behind a passing suite.

**What this gives up.** cl-falsify's statistics, its diagnosis log and its delta-debugging reducer are not available to this suite, and "every cl-falsify tool that applies" from that standard does not apply here. The harness repeats a small part of what cl-falsify does. I'd guess a few hundred lines, and I have not written it.

### Out of scope for v0.1 (stated plainly)

- Semantic levels 2 to 5, left to later versions by Colin's decision in revision 5. Level 1 is in.
- Everything in section 8: the definition language, free text, other Lisp dialects and other languages. v0.1 only keeps the front-end protocol free of Lisp-specific assumptions so they can be added.
- Custom readtables. A form the reader can't parse is kept as text and diffed as text. The escape hatch of section 8 is the later answer.
- Composing or rebasing scripts.
- Circular structure in the in-memory front end.
- Editor plugins.
- Directory and repository diffs. Git does that and calls us per file.

Until revision 5 this list also held three-way merge with the git merge driver, and HTML and CSS output. By Colin's decision both are part of v0.1 now.

## Who benefits

- Anyone who reviews Lisp code: a reindent disappears, a wrap shows as a wrap.
- Test frameworks, for "expected this form, got that one". cl-falsify's failure output shows no structural diff today.
- **cl-falsify's change isolation**, which can then be built once cl-falsify also has child-image runs.
- Tools that rewrite code. A formatter can assert `equivalent-p` at level 1 on its own output.
- Graders and tools that score generated code against a reference (macro-gym wrote its own tree distance for this).
- With the roadmap of section 8: anyone who keeps prose, Markdown or LaTeX in git, where a rewrapped paragraph stops being a rewrite and two edits to one paragraph can merge; mixed documents such as a README with code blocks; and users of other Lisp dialects.

## Portability approach

- Plain ANSI Common Lisp in the core, with no dependencies. The source front end adds at most the chosen reader.
- Each syntax definition is its own ASDF system in the one repository, so the core stays free of dependencies. Only the optional tree-sitter bridge of section 8 would need C libraries, and it would be marked as not portable to every Lisp.
- The simple segmenters of revision 2 need only to tell letters, digits, capitals, spaces and punctuation apart. The standard leaves `alpha-char-p` and `upper-case-p` to the implementation outside the standard characters, so the same text could segment differently on two Lisps. To keep output identical everywhere the library has to carry a small character-class table of its own or depend on `cl-unicode` (in Quicklisp). Not decided. Level 2 for prose (Unicode normal forms) would need a normalisation library such as `uax-15`, seen in Quickdocs and not read.
- No reliance on `sxhash` values in output, so results match across implementations.
- Children are walked as sequences, not by recursion down the `cdr`, so a very long list doesn't exhaust the stack on implementations with small stacks.
- Source is read as characters with UTF-8 stated explicitly. Positions are in characters and lines.
- Number tokens are kept as text and never reprinted, so float printing differences can't leak into a patch.
- CI on the seven Lisps of the maintenance routine, with only SBCL required to pass.
- The test suite needs nothing but the library and the Lisp, so it runs the same way on all seven (section 9). Branch coverage is measured on SBCL only.

## Assumptions (please correct any)

The first, fourth and fifth were the three choices open after the first version. Each says whether the wider scope changes my recommendation. Colin answered the fourth in revision 2, and the first and fifth in revision 3. None of the three is open now.

1. **Decided by Colin in revision 3: a library of its own** ("Standalone"), not a contribution to `diff-backend-lisp-source`. What follows is the reasoning as it stood, kept for the record. Adding alignment inside a form to that project is a legitimate alternative and less work. I recommend a standalone library because that one depends on its author's wider ecosystem and on Eclector, is on GitHub only, and its change model would need to grow for levels 2 to 5. An adapter that presents our scripts as diff-protocol values could come later. This is a judgment call and yours to make. **With the wider scope:** the recommendation stands and is firmer, because a Lisp-source back end can't hold prose or other languages. But the library now sits closer to `diff-protocol` itself, which is a general protocol with an engine per format. That makes the adapter worth more and worth planning earlier, and it makes a conversation with that author more useful than before.
2. **For v0.1, "Lisp code" means Common Lisp source read with the standard readtable.** Section 8 widens it afterwards.
3. **Diff first, merge second**, as argued above. Since revision 5 both are in v0.1, in that order. The added syntaxes follow the same order inside each item: diff, then merge.
4. **My reading of "semantic diff"** as the ladder above is what you meant, or near enough to correct. **With the wider scope:** the reading stands, but the ladder becomes per syntax. Level 1 is general, since each definition declares its trivia. Levels 2 to 4 need tables for each language. In revision 1 I recommended the full ladder for Common Lisp only and level 1 elsewhere. **Answered by Colin in revision 2: the full ladder for all syntaxes, in the roadmap of each.** That recommendation is withdrawn. Two things remain my reading and yours to correct: that this accepts the ladder as the meaning of "semantic diff", and that "full" means levels 1 to 5 and not level 6.
5. **Decided by Colin in revision 3: our own reader.** The reasoning as it stood: the first version said: our own small one unless a look at `rewrite-cl` shows it covers the syntax. I read `rewrite-cl`'s README and searched its parser, but did not test its coverage. Eclector is the most complete reader and the heaviest dependency. **With the wider scope the recommendation changes to our own reader, without the "unless".** B1 re-expresses the Common Lisp reader as the first syntax definition, and a third-party reader can't be re-expressed that way. Eclector could still be an optional front end for code with custom readtables. I'm fairly confident of this, not certain.
6. MIT License, portable CL and a public repo, as in your standing preferences. **Tests do not use cl-falsify** (revision 3, Colin's decision for this library; section 9). This is the one place the pitch departs from the routine's rule to use cl-falsify as the test framework.
7. **The name is `cl-structural-diff`, chosen by Colin.** No library of that name turned up on Quickdocs, in the Quicklisp index or in GitHub code search. GitHub's repository search by name failed, so a repository of that name can't be ruled out.
8. **The definition language has an escape hatch into Lisp code**, chosen by Colin. **Free text, Markdown and LaTeX use only the structure plainly there**, by Colin's direction in revision 2, which replaces "LaTeX is best effort".
9. **"Other popular languages" names no languages yet.** Which ones, and whether through native definitions, the tree-sitter bridge or both, is yours to decide when B4 is planned.
10. **The new items come after v0.1.** You called them additional roadmap items, and in revision 5 you left the additional languages to future versions. Until revision 5 this read "after v0.2".
11. **A level with no meaning for a syntax is listed as not applying, and no meaning is invented for it.** That is the case for plain prose at levels 3 and 5, and for most data formats at the same two. If you see a meaning I missed, such as tracking defined terms in prose, it can be added as a table later.
12. **"Phrases" means spans between punctuation marks**, not grammatical phrases.
13. **"Simple" means our own short rules**, with no aim at conformance to UAX #29, CommonMark or TeX.
14. **"Fails" means the five conditions of the fallback chain**, and every result says which definition and level produced it.
15. **Simplicity governs structure, not claims of equality.** Whitespace or spelling that a definition doesn't understand counts as a real change.
16. **Revision 4: "all output targets" means the four listed in section 4.** My reading.
17. **Revision 4, superseded by revision 5 (HTML and CSS are in v0.1): HTML and CSS come after v0.2 and before the definition language.** Colin said "before the milestones for additional syntax definitions". The definition language comes before every added syntax, so this place meets his words however they are read. A place between the definition language and the first added syntax would meet them too.
18. **Revision 4, superseded by revision 5 (the rules of section 4 hold from v0.1): v0.1 and v0.2 stay as approved.** What they render is brought up to the rules of section 4 in the HTML and CSS milestone. If the rules should hold from v0.1, that work moves earlier. Yours to say.
19. **Revision 4: "meaningful" is as section 4 defines it**, and each level gets its rendering on every output target when the level is built.
20. **Revision 5: "merge" means the whole merge milestone**: the engine, conflicts written into source with markers, and the git merge driver. My reading.
21. **Revision 5: "all output formats" means the four output targets of section 4.** My reading. Whether a merge and its conflicts should show on each of them too is open, and I haven't added it.
22. **Revision 5: "semantic ladder levels" means levels 2 to 5.** Level 1 stays in v0.1 (section 7). My reading, and the one I'm least sure of.
23. **Revision 5: "additional languages" means every syntax other than Common Lisp**, so all of section 8, with the definition language and free text. My reading.
24. **Revision 5: no version after v0.1 has a number.** Level 2 for Common Lisp, which was v0.2, joins the Common Lisp depth track with levels 3 to 5.

## Implementation plan

The implementation plan is in [BUILD-PLAN.md](BUILD-PLAN.md), as milestones, the features in each and the tasks in each feature. Each milestone waits for the maintainer's approval, and in the roadmap milestones each step of the semantic ladder does too.

## Alternatives considered

None were generated. Colin chose this idea, so there is no ranked list of alternatives for this pitch. The design alternatives that were weighed are in "Assumptions" (contribute upstream, or build an engine for diff-protocol) and in sections 6 and 7.

Design alternatives weighed for revision 1:

- **A purely declarative definition language.** Simpler and safer to load. It can't express Common Lisp's reader, Markdown's block pass or indentation-sensitive lexing (section 8). Colin chose the escape hatch.
- **tree-sitter grammars as the only definition format.** The most languages for the least work. It needs C libraries everywhere, has no notion of sentences or words, and would make the Common Lisp front end depend on a foreign grammar. Kept as the optional bridge only.
- **Building the grammar part on `esrap`** (in Quicklisp; a packrat parser whose README says it accepts functions as terminals). A real option for B1. I lean toward a small engine of our own because definitions need lossless trivia, source ranges on every node and recovery from unparseable regions, and because the core has no dependencies. I have not tested how far `esrap` is from that, so this lean is weak.
- **One library per format** sharing a core. Not needed: one repository with one ASDF system per syntax gives the same separation.

Design alternatives weighed for revision 2:

- **Conformance for text formats** (UAX #29 segmentation, the CommonMark parsing strategy, more of TeX). More exact structure, at several times the work. Set aside by Colin's direction. The replaceable segmenters and the fallback chain leave the door open.
- **Falling back per file** when anything in it fails. Simpler to build and to explain. Rejected because one odd table would cost a long document all its structure.
- **Inventing a level 3 for prose**, such as treating every repeated capitalised term as a bound name. Rejected: it would claim equality where the meaning changed.

## Prior art

Full details, with what was read of each, are in the survey.

- **`egao1980/diff-backend-lisp-source` 0.2.2 and `diff-protocol` 0.5.0** (MIT, 2026): form-level diff and three-way merge of CL source on a lossless tree; diffs as values. Closest. Lacks alignment inside a form, formatting-insensitive comparison, merge below a top-level form and any semantic layer. Changing quickly.
- **GrammaTech `resolve`** (AGPL v3, last commit 2022-07-15): tree diff, patch and merge over tree-sitter trees. The licence rules out reuse in an MIT library, and I did not copy or adapt anything from it.
- **`mw-diff-sexp`** (2005, permissive): Levenshtein-like diff of in-memory lists with marker output.
- **`stdiff`** (MIT, 2014): undocumented symbol tree diff with what looks like move detection. Read in part.
- **`vivid-diff`** (MIT, in Quicklisp): positional mismatch marking for test output.
- **`rewrite-cl`** (MIT, in Quicklisp) and **`lisp-source-protocol`** (MIT): lossless readers, not diffs.
- **`macro-gym`** (MIT): Zhang–Shasha distance as a similarity score, SBCL only.
- **Historic:** the CMU AI Repository's `src_cmp` directory lists Mark Kantrowitz's Source Compare (1991) and Stuart Watt's s-expression diff using Series (1994). I read the index pages, not the code. If the Arcanum restoration covers that directory, those two are neighbours of this library.
- **Other languages:** difftastic, Mergiraf, Spork, SemanticDiff, and `sexp-diff` packages in Racket, Chicken and OCaml (the last three seen in search results only).

Added for revision 1:

- **`monkeylib-prose-diff`** (Peter Seibel, 2010, BSD-style licence, in Quicklisp, 1,049 lines, depends on cl-ppcre): the one Common Lisp prose diff found. Its README calls it a work in progress and says it shows sections "moved and also edited". HTML output. No edit script, patch or merge.
- **Markdown parsers, not diffs:** `3bmd` (MIT; a PEG grammar on `esrap`; its README says CommonMark support isn't planned), `cl-markless`, `commondoc-markdown`, `markdown.cl` and others. Only `3bmd` was read.
- **`plump-tex`** (zlib licence, 256 lines): by its own description a rudimentary parser of TeX-like syntax into a DOM. No LaTeX diff found in Common Lisp.
- **Parser libraries:** `esrap`, `parseq` (GPL v2), `maxpc`, `cl-yacc`. Precedent for grammars written as s-expressions. None has declarations for diffing.
- **`garlic0x1/cl-treesitter`** (MIT-style licence, GitHub and Ultralisp): CFFI bindings to tree-sitter. The possible bridge for B4.
- **Outside Common Lisp:** tree-sitter (grammars plus external scanners in C); Mergiraf's language profiles, the nearest thing found to the diff-facing declarations; LastMerge and MergirafSemi (preprints on generic and semistructured merge); latexdiff (word-level LaTeX diff in Perl). Named from memory and not opened: wdiff and `git diff --word-diff`, pandiff, the tree-sitter grammars for Markdown and LaTeX, GumTree's per-language tree generators.

## Fold-in verdict

**A library of its own, built so that cl-falsify can use it.**

- cl-falsify is the closest fit, because change isolation needs this engine. But a diff has users who never run a test (code review, git, formatters, editors), cl-falsify's API is promised to stay stable, and its source reader is built on the standard reader (per the helper pass), which drops comments and interns symbols, so it is not the lossless reader needed here. Folding in would tie a general tool to a test framework.
- The dependency runs one way: cl-falsify may use cl-structural-diff for change isolation and for failure output. Since revision 3, cl-structural-diff does not use cl-falsify anywhere, its test system included.
- The wider scope makes folding in less apt still: a library that diffs Markdown and LaTeX does not belong inside a test framework.
- cl-api-ledger could compare default forms at level 2 or 3 instead of as printed text. It would still report `(+ 1 2)` against `3`, because calling those equal needs evaluation.
- cl-assay could render expansion diffs with it. cl-residue could show the inside of a changed value. cl-feature-matrix shares the reader question and could supply feature sets for level 2.
- cl-interleave and cl-failpoints have no connection.

## Uncertainties

- The survey is metadata-only, and GitHub repository search failed again, so a repository that never uses the searched phrases could have been missed.
- I did not read the earlier pitches and surveys in full myself; a helper pass did.
- `diff-backend-lisp-source` changed as recently as 2026-12-17. Its gaps are true of the commits I read.
- `resolve` references a Lisp software class in its code that I did not trace, so "does not handle Common Lisp source" is what its README implies, not something I verified.
- The matching design is argued from known algorithms and has not been prototyped. Its quality on real Lisp diffs is unknown until M3 of the build plan (matching and edit scripts).
- How much of semantic level 3 survives the conservative rule on unknown macros is unknown.
- Colin's report that earlier work was "woefully incomplete" could not be checked against his past searches. This survey supports it for the older and packaged work and disputes it for `resolve` and the diff-protocol family.
- difftastic's Common Lisp support, GumTree, Zhang–Shasha and Chawathe et al. are cited from memory.
- Spork's arXiv page shows a single version and a journal DOI. I did not read the journal version, so I can't say whether the two differ.

Added for revision 1:

- **Whether one definition language is enough is unproven.** In revision 1 I thought it more likely than not that the definitions for Common Lisp, Markdown and LaTeX would end up mostly escape-hatch code. **Revision 2 changes that guess for two of the three.** With only plain structure claimed and the three line-oriented forms in the language, I now think it more likely than not that Markdown and LaTeX are mostly declarative, with a few hand-written rules. I hold that with low confidence. Common Lisp's definition I still expect to be mostly escape-hatch code. Plain text, the other Lisp dialects and regular data formats should be mostly declarative. Nothing here has been prototyped.
- The extended survey is metadata-only too, and thinner outside Common Lisp. Its GitHub code-search hits for prose and word diffs were listed, not opened.
- UAX #29 was read as a draft of revision 42, not the final annex. The TeXbook and TeX by Topic were not opened. The reader algorithm and the syntax differences between Lisp dialects are from memory.
- Whether tree-sitter trees give enough to restore the source text exactly (needed for the bridge's round trip) is from memory, not checked.
- LastMerge (arXiv 2507.19687) shows one version. MergirafSemi (arXiv 2608.11345) shows two, the second dated 2026-08-24. Neither page showed a journal reference or DOI when read, so I can't say whether a published version exists or differs. Both are preprints, and I read the abstract pages only.
- `3bmd`'s and `plump-tex`'s parse trees were not checked for losslessness, and `cl-unicode`'s coverage of segmentation properties was not checked.
- No effort estimates are given for the new items. The sizes in the plan are guesses.
- spec.commonmark.org was refused by the workspace network settings for direct download. The current spec was read from the project's GitHub source instead.

Added for revision 2:

- **The ladder table is uneven in how well it is grounded.** The Markdown row was checked against the CommonMark spec. The LaTeX, Lisp dialect, popular-language and data-format rows are from memory. The plain-text row is my own proposal.
- **Whether levels 2 to 4 earn their cost outside code is unmeasured.** For Markdown and LaTeX labels I expect level 3 to be cheap and useful. For prose, level 2 (quote and dash styles) may matter to few people. I have no data either way.
- **"Does not apply" for prose at level 3 is a judgment.** Colin knows linguistics better than I do. If there is a marking of binding in plain text that I've overlooked, the cell should change.
- **The fallback chain is a design on paper.** The fourth condition (no better than primitive) depends on a measure of "how much text changed" that I have not tested, and computing both diffs for every region costs time.
- **Merge across a fallback boundary** (one region merged by sentences, its neighbour by lines) has not been thought through beyond the rule that both sides use the same definition.
- Revision 2 ran no new searches. Whether an existing tool already does label-aware LaTeX diffs or spelling-insensitive Markdown diffs was not surveyed.

Added for revision 3:

- **"Full coverage" is my proposal, not Colin's wording.** He said the suite should be "independent, dependency-free". The four parts in section 9, sb-cover and the deliberate-break checks among them, are what I'd take it to mean.
- **Whether ASDF with UIOP counts as a dependency** is a judgment I made one way. If it counts, the runner script needs a few lines per implementation to exit with a status code.
- **The harness is unwritten.** Its size is a guess. Without a shrinker, a failing trial may be larger than one would like to read.
- **The deliberate-break script is a design on paper.** Running each break in a fresh image costs time on seven Lisps, so it may have to run on SBCL only.
- **The load-cycle check used toy systems on one implementation.** It says nothing about how Quicklisp or Ultralisp would treat two projects that depend on each other, which no longer arises.
- **Change isolation also needs child-image runs in cl-falsify**, by its README. This library is necessary for that feature and not sufficient.

Added for revision 4:

- **The table of what each level shows is a design on paper.** Nothing is prototyped. How a rename or a unit summary reads in a side-by-side text view is the part I'm least sure of.
- **Revision 4 ran no new searches.** By the survey, `monkeylib-prose-diff` writes HTML, so HTML output of a prose diff is not new in Common Lisp. Whether `diff-backend-lisp-source`, `resolve` or tools outside Common Lisp render structural or semantic diffs to HTML was not surveyed.
- **Level 5 can show only where its optional system is loaded.** Without it a rendering stops at level 4, and names that level.
- **A marker tree of a source diff is an addition.** It is there so that the marker tree can show levels 1 and 2, which have nothing to show on in-memory trees. Its use beyond tests is a guess.
- **One description of a diff for four targets is unproven.** The ranges and the marker tree may need things the HTML does not.

## Sources consulted

Read on 2026-12-18 unless marked.

- Common Lisp code, read from clones and MD5-checked Quicklisp archives, never loaded or run: `michaelw/mw-diff-sexp`, `egao1980/diff-protocol`, `egao1980/diff-backend-lisp-source`, `egao1980/lisp-source-protocol`, `egao1980/revision-protocol`, `GrammaTech/resolve`, `chiku-samugari/stdiff`, `jborkowski/macro-gym`, `genworks/ingot`; from Quicklisp 2026-11-29: `vivid-diff`, `rewrite-cl`, `cl-difflib`, `diff`, `clos-diff`, `trivial-macroexpand-all`.
- difftastic README, version 0.72.0: https://docs.rs/crate/difftastic/latest/source/README.md
- Mergiraf architecture and supported languages: https://mergiraf.org/architecture.html, https://mergiraf.org/languages.html
- Larsén, Falleri, Baudry and Monperrus, "Spork: Structured Merge for Java with Formatting Preservation", arXiv 2202.05329 v1 (2022-02-10), DOI 10.1109/TSE.2022.3143766. Abstract page read; the journal version not read.
- "SemanticDiff vs. Difftastic", Michael Müller, 2024-02-05: https://semanticdiff.com/blog/semanticdiff-vs-difftastic
- Martin Fowler, "Semantic Diff", 2004-12-06: https://www.martinfowler.com/bliki/SemanticDiff.html
- Partush and Yahav, "Abstract Semantic Differencing via Speculative Correlation", OOPSLA 2014, through the authors' summary page: https://csaws.cs.technion.ac.il/~yahave/blog/semantic-diff.html
- Arun Isaac, "Semantically meaningful S-expression diff", FOSDEM 2021 (abstract): https://archive.fosdem.org/2021/schedule/event/sexpressiondiff/
- CMU AI Repository, `lang/lisp/code/tools/src_cmp/`: https://www.cs.cmu.edu/Groups/AI/lang/lisp/code/tools/src_cmp/0.html
- Added for revision 1, read on 2026-12-18:
  - tree-sitter documentation, "External Scanners": https://tree-sitter.github.io/tree-sitter/creating-parsers/4-external-scanners.html
  - Mergiraf documentation, the page on adding a language, on mergiraf.org.
  - Common Lisp HyperSpec, `set-macro-character` (page `f_set_ma.htm` of the LispWorks copy).
  - Overleaf, "Table of TeX category codes"; Wikibooks, "TeX/catcode".
  - CommonMark Spec 0.31.2 (2024-01-28), appendix "A parsing strategy", read from https://raw.githubusercontent.com/commonmark/commonmark-spec/master/spec.txt
  - Unicode Standard Annex #29, "Unicode Text Segmentation", draft of revision 42 for Unicode 15.1 (2023-05-11), from unicode.org. The final annex not read.
  - latexdiff manual page, version 1.4.0, as packaged in Arch Linux's texlive-doc.
  - Duarte, Borba and Cavalcanti, "LastMerge", arXiv 2507.19687 v1 (2025-07-25): https://arxiv.org/abs/2507.19687. Abstract page only.
  - Lopes, Borba, Accioly and Cavalcanti, on language-agnostic semistructured merge (MergirafSemi), arXiv 2608.11345 v2 (2026-08-24): https://arxiv.org/abs/2608.11345. Abstract page only.
  - Common Lisp code, read from MD5-checked Quicklisp archives and one clone, never loaded or run: `monkeylib-prose-diff`, `plump-tex`, `esrap`, `3bmd`, `parseq`; `garlic0x1/cl-treesitter` at commit 5bc751b.
- Added for revision 2, read on 2026-12-18: further sections of the CommonMark Spec 0.31.2 from the same source (hard line breaks, lists and list markers, indented and fenced code blocks, setext headings, emphasis rules, reference links and label matching).
- Added for revision 3, read on 2026-12-18: thephoeron/cl-falsify at commit 760210f (`cl-falsify.asd`, the README's sections on tests, limits and roadmap, the opening of `tests/bootstrap.lisp`, and the line on change isolation in `notes/pitch.md`); the coverage standard in the maintenance routine's notes, in Colin's words of 2026-12-14. Run on 2026-12-18: a toy pair of ASDF systems on SBCL 2.6.11 with ASDF 3.3.1; `(require :sb-cover)` in the same SBCL, from the sbcl.org binary release, which loaded it.
- **From memory, not opened, for revision 3:** that the standard's `make-random-state` takes no numeric seed.
- **From memory, not opened, for revision 2:** LaTeX's `\label`, `\ref`, `\cite`, `\bibitem` and `\newcommand`; the scope rules of other languages.
- **From memory, not opened:** the TeXbook and TeX by Topic; section 2.2 of the HyperSpec (the reader algorithm); the reader syntax of Scheme, Emacs Lisp and Clojure.
- **From memory, not opened:** Zhang and Shasha (1989) on tree edit distance; Chawathe, Rajaraman, Garcia-Molina and Widom (1996) on change detection in hierarchical data; Falleri et al. (2014) on GumTree (named by Mergiraf's page as HAL hal-01054552); Zeller (1999), as cited in the cl-falsify pitch.

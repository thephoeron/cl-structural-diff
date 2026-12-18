# cl-structural-diff build plan

This is the implementation plan from [PITCH.md](PITCH.md), laid out as a
hierarchy three levels deep:

1. **Milestones** (`M1`, `M2`, ...): each becomes a GitHub milestone.
2. **Features** (`F1.1`, `F1.2`, ...): each becomes an issue in its milestone.
3. **Tasks** (the bullets under a feature): each becomes a sub-issue of
   that feature's issue. A feature with only one task stays a single issue,
   with no sub-issue.

Each milestone starts only after Colin approves it, as the pitch says. In
the roadmap milestones (M9 to M13) each feature is its own approval as well,
because the pitch makes every step of the semantic ladder a separate
decision. The novelty survey is done; see [SURVEY.md](SURVEY.md).

Section numbers below ("section 8") are the numbered parts of the pitch's
"The idea".

**Tests.** By Colin's decision of 2026-12-18 the test suite is independent
and has no dependencies: `cl-structural-diff/tests` depends on
`cl-structural-diff` and on nothing else. It does not use cl-falsify or any
other test library, because cl-falsify is to depend on this library. The
suite brings its own small harness in plain ANSI Common Lisp (M1). Every
feature's tests follow the pitch's section 9: every exported symbol tested,
branch coverage measured on SBCL with sb-cover, and each test shown able to
fail. How "full coverage" is measured is the pitch's proposal, not yet
confirmed (D1).

Every syntax added in M10 to M12 passes the definition tests of F9.6 and
the merge properties of F8.5. Every level of every syntax is tested both
ways: text changed only by that level's rewrites compares as equal at that
level and as changed one level down, and the smallest change the level must
not hide still shows.

**Decided already** (Colin, 2026-12-18): the name `cl-structural-diff`; a
library of its own, not a contribution to another project; a reader of our
own; one syntax definition language with an escape hatch into Lisp code; the
full ladder of semantic levels 1 to 5 in the roadmap of every syntax; free
text, Markdown and LaTeX kept to the structure plainly there, with a fallback
to more primitive diffs; a dependency-free test suite.

**No sizes or dates.** The pitch gives no version numbers or durations after
v0.2, because they can't be estimated honestly before v0.1 exists. Its rough
size guesses are in the notes on M9 to M12. Across syntaxes it guesses that
levels 2 and 4 are small, and that level 3 is small for Markdown and LaTeX
labels, moderate for each Lisp dialect and large for each mainstream
language.

## Open decisions

These are Colin's to make. None of them is decided by this plan. Each comes
from the pitch, which states its lean.

- **D1, what "full coverage" means** (before M1): the pitch proposes four
  parts: every exported symbol has a test; branch coverage on SBCL with
  sb-cover, every branch reached or listed with a reason; deliberate-break
  checks that can be rerun; and the harness and generators covered like
  any other code.
- **D2, whether ASDF's bundled UIOP counts as a dependency** (before M1):
  the pitch counts ASDF and UIOP as the build tool and would use UIOP only
  in the runner script, for the exit status.
- **D3, what v0.1 includes** (before M2): the pitch's scope is M1 to M7,
  with merge and semantic levels 2 to 5 left out of v0.1.
- **D4, the merge design** (before M8): the pitch leans to a recursive
  three-way merge of child sequences over matched nodes, with conflicts
  offered through restarts and a text fallback. The alternative is the
  encoding Spork and Mergiraf use.
- **D5, which track comes first after v0.2** (before M9): breadth (M9 to
  M12) or depth for Common Lisp (M13). The pitch would take M9 and then
  plain text with comments, and wants M9 before level 3 so that binding
  tables are declared once.
- **D6, character classes** (before M10): a small character-class table of
  the library's own, or a dependency on `cl-unicode`, so that text segments
  the same way on every Lisp.
- **D7, the order of the Lisp dialects** (before M11): Scheme, Emacs Lisp,
  and Clojure with EDN.
- **D8, the other languages and the route to them** (before M12): which
  languages, and whether through native definitions, an optional
  tree-sitter bridge, or both. The pitch states one objection to this
  milestone: mature tools exist for popular languages outside Common Lisp.
- **D9, level 3's strict default** (before M13): the pitch makes no claim
  about operators it doesn't know, and asks for a measurement on real code
  before level 3 is promised.
- **D10, an adapter to diff-protocol** (any time after M3): the pitch
  suggests presenting edit scripts as diff-protocol values, and talking to
  that project's author.

## M1. Skeleton and test harness

### F1.1 System, packages and conditions

- Add `cl-structural-diff.asd` with no dependencies, and the
  `cl-structural-diff/tests` system that depends on it alone, with Claude
  as `:author`, Colin as `:maintainer`, the MIT licence and a SemVer
  version.
- Define the packages for the core (nodes, matching, edits) and a top-level
  package.
- Define the library's condition hierarchy, with `diff-fallback` (working
  name) as a condition that is not an error.
- Add `docs/` with one stub page per layer.

### F1.2 Test harness with no dependencies

- Write named groups of checks in plain ANSI Common Lisp inside the test
  system. An error that escapes a group counts as one failed check.
- Write a small random number generator in integer arithmetic, so that a
  seed replays the same trial on every implementation.
- Write seeded trials that run from small sizes upward and record the seed
  of every trial. No shrinker at first.
- Print failures plainly, never through this library's own diff.
- Add a runner that exits non-zero on failure.
- Test the harness before anything relies on it: a false check is reported
  as failed, an escaping error is caught and counted, a seed replays the
  same trial, and the exit status follows the result.

### F1.3 Coverage and deliberate-break scripts

- Add a check that walks the package's external symbols against the
  suite's table, so an export without a test fails the suite.
- Add a separate sb-cover branch-coverage script for SBCL. The test system
  does not load sb-cover.
- Add a table of deliberate breaks, each naming the checks that must then
  fail, and a script in plain Common Lisp that applies them one at a time
  in a fresh image.
- Keep a list of branches that can't be reached, each with its reason.

### F1.4 Continuous integration

- Add a GitHub Actions workflow on Linux for the seven Lisps Colin's other
  libraries use (SBCL, CCL, ECL, ABCL, Clasp, CLISP, CMUCL), with only SBCL
  required to pass and every result visible.
- List each implementation, version and result in the README.

## M2. Tree model and in-memory front end

### F2.1 Node protocol

- Define the node protocol: kind, label, ordered children, and optionally a
  source range and the trivia around the node.
- Keep everything specific to Lisp out of the core, so that syntax
  definitions can produce the same nodes later.
- Walk children as sequences, not by recursion down the `cdr`, so a very
  long list doesn't exhaust the stack.

### F2.2 In-memory front end

- Turn conses (dotted lists included), vectors, strings and atoms into
  nodes.
- Compare other objects as leaves by a test the caller supplies, with a
  generic function to open up a class.
- Signal a clear error on circular structure, which is out of scope.

### F2.3 Hashing

- Give every subtree a hash of its content with formatting left out.
- Keep `sxhash` values out of all output, so results match across
  implementations.

### F2.4 Generators

- Write generators for trees and for edits to trees, for the seeded trials
  of M3.

## M3. Matching and edit scripts

### F3.1 Matching

- Match identical subtrees, largest first, wherever they sit.
- Align the children of each matched pair as sequences, anchored on those
  matches, pair the children that line up but differ by similarity, and
  recurse.
- Use exact tree edit distance only on small subtrees under a node budget,
  with "replace" as the result over budget.
- Break ties by position, never by hash value, so output is deterministic.

### F3.2 Edit scripts

- Define the edits (insert, delete, replace, move), each addressed by a
  path against the base tree.
- Show wrap and unwrap as such, stored as an insert plus a move.
- Print scripts as plain s-expressions and read them back.
- Give every edit, and every region reported as equal, a record of how it
  was produced (definition, granularity, level, fallback reason), ready for
  the later milestones.

### F3.3 The operations

- Implement `diff`, `apply-edits` and `invert`.
- Implement `similarity` and `equivalent-p`.
- Make any subset of a script whose edits don't overlap apply to a
  well-formed tree.
- Add the hook for semantic levels and ship level 1 (layout) with it.

### F3.4 Marker-tree rendering

- Render a diff of in-memory trees as a marker tree, for the REPL and for
  tests.

### F3.5 Properties

- Run as seeded trials: applying `(diff a b)` to `a` gives `b`; inverting
  undoes; `(diff a a)` is empty; non-overlapping subsets apply cleanly.
- Check that the same input gives the same script on every implementation.
- On small generated trees, compare the script cost with exact tree edit
  distance and report the ratio. The ratio is reported, not promised.

## M4. Lossless source reader

### F4.1 The reader

- Read a file or string into a tree that keeps comments and whitespace,
  with a source range on every node. Read characters as UTF-8, stated
  explicitly, with positions in characters and lines.
- Keep both branches of `#+` and `#-`, never evaluate `#.`, and never
  intern a symbol: tokens stay tokens.
- Keep number tokens as text and never reprint them.
- Assume the standard readtable. Keep a form with an unknown reader macro,
  or one that can't be parsed, as opaque text.

### F4.2 Writing back

- Write a tree back to text, giving the original text exactly.
- Ship the round-trip check as a plain function that needs no test
  framework.

### F4.3 Round trip over real code

- Write a generator for source text.
- Run the round-trip check over a corpus of real source files, read as
  data only and never loaded.

## M5. Source diff

### F5.1 Top-level keys

- Match top-level forms by key first (`defun foo`,
  `defmethod m :around (c t)` and so on), with any reader-conditional guard
  as part of the key, and pair leftovers by content.

### F5.2 Text rendering

- Render the original text with changed ranges marked, inline or side by
  side, with optional ANSI colour.
- Return the changed ranges as data (line and column), for editors.

### F5.3 Source patching

- Apply a script to a source tree and write it back so that only the
  touched ranges change. Untouched code keeps its formatting and comments
  byte for byte.

## M6. Git external diff

### F6.1 The command

- Add a small command that git can call as an external diff for Lisp
  files.
- Document the git configuration that uses it.

## M7. v0.1

### F7.1 Documentation

- Write the README sections: what it is, a quick start, and what it does
  not do.
- Write a guide to the tree model, edit scripts and rendering.
- Write the API reference with a docstring for every exported symbol.

### F7.2 Coverage evidence

- Bring the suite to the standard of F1.3: every exported symbol tested,
  every branch reached or listed, and every deliberate break caught.
- Publish the coverage report and the list of breaks with the release.

### F7.3 Release readiness

- Check every result on the seven Lisps and record it in the README.
- Write the release notes and changelog for 0.1.0. Colin makes the tag.

## M8. v0.2: three-way merge and level 2

### F8.1 Merge engine

- Merge two edit scripts made from one base: take the edits that don't
  overlap and report the ones that do, by the design chosen in D4.
- Represent conflicts as data and offer them through restarts.
- Fall back to text for parts that won't parse or that pass the node
  budget.

### F8.2 Conflicts in source

- Write a conflict into the source file with markers, keeping the
  formatting of everything around it.

### F8.3 Git merge driver

- Add a command that git can call as a merge driver, and document the
  configuration.

### F8.4 Semantic level 2 for Common Lisp

- Treat equivalent spellings as equal, such as `'x` and `(quote x)`, `#'f`
  and `(function f)`, letter case of symbols, and number spellings.
- Resolve `#+` and `#-` against a named feature set.
- Track the package context from `in-package` and `defpackage` forms, read
  as data.

### F8.5 Merge properties

- Run as seeded trials: merging a change against an unchanged side gives
  the change; merging two identical changes gives one; edits that don't
  overlap merge without conflict.
- Check level 2: text changed only by its rewrites compares as equal at
  level 2 and as changed at level 1, and the smallest change it must not
  hide still shows.

## M9. Roadmap B1: the syntax definition language

The pitch calls this the largest design risk. It also carries the tables
for the semantic levels and the fallback declaration. Design it against
three syntaxes at once (Common Lisp, plain text and Markdown), as the pitch
suggests.

### F9.1 Lexical and structure rules

- Define lexical rules: the tokens, and which of them are trivia.
- Define structure rules as s-expressions in the style of a parsing
  expression grammar, with a source range on every node.
- Add the three line-oriented forms that text formats need (section 8).

### F9.2 Diff-facing declarations

- Declare atomic node kinds, keyed children, and unordered parents with
  the signature of their children.
- Declare embedded syntaxes, such as prose inside a comment.
- Declare the tables for each semantic level that applies to the syntax.
- Declare the fallback: which more primitive definition reads a region
  this one can't.

### F9.3 The escape hatch

- Let any lexical or structure rule be a Lisp function with a fixed
  contract: given the input, a position and the definition's state, return
  a node and a new position, or fail. It must not evaluate the text it
  reads.
- Document that a definition is code, loaded only from systems the user
  installs and never from the files being compared.

### F9.4 The fallback chain

- Build in the `lines` and `tokens` definitions.
- Fall back per region, not per file, on the five conditions of section 8:
  unparsed, round trip broken, over budget, no better than primitive, and
  level not claimable.
- Record the definition, granularity, level and fallback reason on every
  result. Show them as a summary line and an optional tag on each hunk.
- Signal `diff-fallback` at each fallback, with a restart that picks
  another definition and a strict mode that makes any fallback an error.
- In a merge, use the same definition for both sides of a region.

### F9.5 Common Lisp as the first definition

- Re-express the reader of M4 as the first syntax definition.
- Check that it gives the same trees as M4 over the test corpus.

### F9.6 Tests for definitions

- Provide, for any definition, the round-trip check and the checks that a
  region which can't be parsed still diffs, patches and merges, that every
  result carries its record, and that no result changes more text than the
  line diff of the same region.

## M10. Roadmap B2: free text, kept simple

Plain text, comments and docstrings, Markdown and LaTeX share one prose
model and differ only in their blocks and formatting marks. None aims at
conformance to UAX #29, CommonMark or TeX. The pitch guesses the structure
steps of plain text and comments are small, and those of Markdown and LaTeX
moderate.

### F10.1 The prose model

- Define block, sentence, phrase and word, with formatting as spans around
  words, each segmenter a replaceable function.
- Settle D6, so that segmentation is the same on every Lisp.

### F10.2 Plain text: structure, level 1, fallback and merge

- Read paragraphs separated by blank lines. A reflowed paragraph is no
  change and a moved paragraph is a move.
- Merge edits to different sentences of one paragraph.

### F10.3 Comments and docstrings: structure, level 1, fallback and merge

- Declare comment and docstring text as embedded prose on the Common Lisp
  definition, with comment leaders as trivia.

### F10.4 Markdown: structure, level 1, fallback and merge

- Recognise blocks by the marker a reader sees: heading, paragraph, list
  and list item, block quote, fenced code, indented code, thematic break,
  table row and link definition.
- Recognise the formatting spans: emphasis, strong, code span, link and
  image.
- Hand fenced code to the definition installed for its language.
- Treat whitespace that carries meaning as a real change (section 8).

### F10.5 LaTeX: structure, level 1, fallback and merge

- Recognise blocks: sectioning commands, environments by name, paragraphs
  and display math.
- Treat a command with one braced argument in running text as a formatting
  span, and inline math and unknown commands as atoms.

### F10.6 Level 2, spelling, for each text syntax

- Plain text and comments: Unicode normal form, quote styles, hyphen and
  dash, and letter case, each opt-in.
- Markdown: the equivalent spellings listed in the pitch's table.
- LaTeX: a short table of equivalent spellings, each opt-in.

### F10.7 Level 3, binding, where it applies

- Comments and docstrings: a mention of a name the code renames joins that
  rename. Level 3 does not apply to plain prose itself.
- Markdown: link labels with their definitions.
- LaTeX: `\label` with the `\ref` family, `\bibitem` with `\cite`, and a
  `\newcommand` name with its uses.

### F10.8 Level 4, unit summaries

- Plain text: a summary per paragraph. Markdown: per section. LaTeX: per
  section and per environment.

### F10.9 Level 5, rendering, as optional systems

- Add optional systems that compare rendered output, where a renderer or a
  TeX engine is available. Level 5 does not apply to plain prose.

## M11. Roadmap B3: other Lisp dialects

Scheme, Emacs Lisp, and Clojure with EDN, in the order of D7. Each should be
a short definition, mostly declarative. The pitch's notes on their syntax
are from memory and need checking first.

### F11.1 Structure, level 1, fallback and merge for each dialect

- Check the dialect's reader syntax at its source.
- Write the definition and run the definition tests of F9.6 on it.

### F11.2 Level 2, spelling, for each dialect

- Add the table of equivalent spellings for the dialect.

### F11.3 Level 3, binding, for each dialect

- Add the dialect's binding forms, under the same rule on unknown macros
  as Common Lisp.

### F11.4 Level 4, a summary per definition

- Add the summary per definition for the dialect.

### F11.5 Level 5, expansion, as optional systems

- Add an optional system that calls the dialect's own implementation.

## M12. Roadmap B4: other popular languages

Which languages and by which route is D8. Each language gets the levels
that apply to it. The pitch guesses each mainstream language is large if
written natively, and level 3 large for each.

### F12.1 Data formats

- Write native definitions for JSON and TOML, with key order handled
  through unordered parents.
- Add levels 2 and 4 for them. Levels 3 and 5 do not apply, except where a
  format has anchors and references.

### F12.2 Optional tree-sitter bridge

- Add an optional system that turns tree-sitter parse trees into nodes,
  marked as not portable to every Lisp, if D8 says so.

### F12.3 The first mainstream language: structure, level 1, fallback and merge

- Write the definition for the language Colin picks, natively or over the
  bridge, and run the definition tests of F9.6 on it.

### F12.4 Levels 2 to 5 for that language

- Add level 2 (literal spellings, quote styles, redundant parentheses).
- Add level 3 (local names, by the language's scope rules).
- Add level 4 (a summary per function, class or method).
- Add level 5 only where the language has macros or a preprocessor.

## M13. Roadmap, depth: Common Lisp levels 3 to 5

Levels 1 to 4 never evaluate code and never call two things equal without
saying under which assumption.

### F13.1 Level 3, binding

- Measure on real code how often the strict default can make a claim (D9).
- Add tables of which positions bind and which are evaluated, for the
  standard operators, extensible by the user.
- Report a consistent renaming of local variables and local functions as
  one rename in its scope.

### F13.2 Level 4, a summary per definition

- Report per definition what changed: lambda list, docstring or body.
- Report a top-level rename with its call sites in the file as one change.

### F13.3 Level 5, expansion, as an optional system

- Add a separate optional system that compares macroexpansions up to
  gensym names. It loads the code, so it is opt-in and built only when
  there is a user for it.

# cl-structural-diff build plan

This is the implementation plan from [PITCH.md](PITCH.md), laid out as a
hierarchy three levels deep:

1. **Milestones** (`M1`, `M2`, ...): each becomes a GitHub milestone.
2. **Features** (`F1.1`, `F1.2`, ...): each becomes an issue in its milestone.
3. **Tasks** (the bullets under a feature): each becomes a sub-issue of
   that feature's issue. A feature with only one task stays a single issue,
   with no sub-issue.

Each milestone starts only after Colin approves it, as the pitch says. In
the roadmap milestones (M10 to M14) each feature is its own approval as well,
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
fail. How "full coverage" is measured is the pitch's proposal, which Colin
accepted with the plan for M1 (D1).

Every syntax added in M11 to M13 passes the definition tests of F10.6, the
merge properties of F7.4 and the checks of F8.5 on every output target.
Every level of every syntax is tested both ways: text changed only by that
level's rewrites compares as equal at that level and as changed one level
down, and the smallest change the level must not hide still shows.

**What v0.1 includes.** By Colin's decision of 2026-12-18 (D3), v0.1
includes three-way merge and all output formats. The additional languages
and the semantic ladder levels are left to later versions on the roadmap.
In this plan v0.1 is M1 to M9: everything up to the git external diff (M1
to M6), three-way merge with its git merge driver (M7), all four output
targets (M8), and a merge shown on every output target with the release
(M9). Semantic levels 2 to 5 for Common Lisp (M14) and every other syntax
(M10 to M13) come after v0.1, and no version
after v0.1 has a number yet. Level 1 (layout) stays in v0.1. It is the
default comparison of the source diff, and without it a reindented form
would show as a change. That, and the other readings of his words, are the
plan's own and are listed in D12.

**Output targets and levels.** By Colin's request of 2026-12-18 the plan
has HTML with CSS as an output target (M8), and every semantic level is to
show in a meaningful way on every output target. The plan counts four
output targets (D11, by Colin's decision): the marker tree, the text view
(plain or with ANSI colour, which is also what the git command prints), the
changed ranges as data, and HTML with CSS. The pitch's section 4 has a table
of what each level shows. Two rules carry it through the plan:

- A level is finished for a syntax only when every output target built by
  then shows what the level found. So every feature from M10 on that adds
  one of levels 2 to 5 has a task for it. Level 1 of a new syntax needs
  none: it shows through the names its definition declares (F10.2), and
  the checks of F8.5 cover it.
- An output target is finished only when it shows every level built by
  then. M8 does this for level 1, the only level in v0.1.

Levels 2 to 5, and every syntax other than Common Lisp, are built after
v0.1. They reach HTML and the other targets through the first rule, not
through M8. M1 to M6 are unchanged: what they render is brought up to
these rules in F8.2.

**Decided already** (Colin, 2026-12-18): the name `cl-structural-diff`; a
library of its own, not a contribution to another project; a reader of our
own; one syntax definition language with an escape hatch into Lisp code; the
full ladder of semantic levels 1 to 5 in the roadmap of every syntax; free
text, Markdown and LaTeX kept to the structure plainly there, with a fallback
to more primitive diffs; a dependency-free test suite; HTML with CSS output,
placed before the milestones for additional syntax definitions; a meaningful
rendering of every semantic level on every output target; what "full
coverage" means (D1); ASDF's bundled UIOP not counted as a dependency (D2);
v0.1 to include merge and all output formats (D3).

**No sizes or dates.** The pitch gives no version numbers or durations after
v0.1, because they can't be estimated honestly before v0.1 exists. Its rough
size guesses are in the notes on M10 to M13. Across syntaxes it guesses that
levels 2 and 4 are small, and that level 3 is small for Markdown and LaTeX
labels, moderate for each Lisp dialect and large for each mainstream
language.

## Decisions made

Colin made D1 to D3 on 2026-12-18, and D4 and D11 on 2026-12-19. They
keep their numbers.

- **D1, what "full coverage" means**: as the pitch proposes, in four
  parts: every exported symbol has a test; branch coverage on SBCL with
  sb-cover, every branch reached or listed with a reason; deliberate-break
  checks that can be rerun; and the harness and generators covered like
  any other code. Colin approved the plan for M1 that stated it, and M1 was
  built to it.
- **D2, whether ASDF's bundled UIOP counts as a dependency**: it does not.
  ASDF and UIOP count as the build tool, and UIOP is used only in the
  runner script, for the exit status. Approved with D1.
- **D3, what v0.1 includes**: in Colin's words, "I want v0.1 to include
  merge and all output formats. We can leave the additional languages and
  semantic ladder levels to future versions in the roadmap." Until then the
  pitch's scope was M1 to M7 as they stood, without merge or HTML. The plan
  now takes v0.1 as M1 to M9. How it reads his words is in D12.
- **D4, the merge design**: the first of the three designs the plan for M7
  set out, in Colin's words "Build to this plan with Choice 1 for D4":
  merge the two edit scripts that the diff makes from the base, taking
  every edit the other side doesn't conflict with. The pitch leaned to a
  recursive three-way merge of child sequences; the third choice was the
  encoding Spork and Mergiraf use.
- **D11, the readings behind M8**: the four output targets are the marker
  tree, the text view, the ranges and HTML, and merges stay off them in
  M8. Colin approved the plan for M8 that suggested this, in his words
  "Build to this plan", when asked whether to build it "with option 1 for
  D11". Conflicts stay as data and as git markers in the merged file, as
  M7 built them, and the git command has no switch for HTML.
  Amended on 2026-12-19, after M8 was merged: Colin asked "Can you add
  HTML output for a merge and its conflicts to Milestone 9?", and when
  asked whether a merge should show on all four output targets, answered
  "Yes, let's do all four. At the end of Milestone 9 instead of the
  beginning." So a merge and its conflicts show on the marker tree, the
  text view, the ranges and HTML in F9.4, the last feature of M9. The git
  command still has no switch for HTML.

## Open decisions

These are Colin's to make. None of them is decided by this plan. Each comes
from the pitch, which states its lean, except D12, which lists the plan's
own readings of his words.

- **D5, which track comes first after v0.1** (before M10): breadth (M10 to
  M13) or depth for Common Lisp (M14). The pitch would take M10 and then
  plain text with comments, and wants M10 before level 3 so that binding
  tables are declared once. Level 2 for Common Lisp (F14.1) needs nothing
  from M10, so it could come before either track.
- **D6, character classes** (before M11): a small character-class table of
  the library's own, or a dependency on `cl-unicode`, so that text segments
  the same way on every Lisp.
- **D7, the order of the Lisp dialects** (before M12): Scheme, Emacs Lisp,
  and Clojure with EDN.
- **D8, the other languages and the route to them** (before M13): which
  languages, and whether through native definitions, an optional
  tree-sitter bridge, or both. The pitch states one objection to this
  milestone: mature tools exist for popular languages outside Common Lisp.
- **D9, level 3's strict default** (before F14.2): the pitch makes no claim
  about operators it doesn't know, and asks for a measurement on real code
  before level 3 is promised.
- **D10, an adapter to diff-protocol** (any time after M3): the pitch
  suggests presenting edit scripts as diff-protocol values, and talking to
  that project's author.
- **D12, the readings behind v0.1's scope** (before M7). Colin's words are
  in D3. Five things are the plan's reading. "Merge" is taken as all of
  M7: the engine, conflicts written into source, and the git merge driver.
  "Semantic ladder levels" is taken as levels 2 to 5; level 1 (layout)
  stays in v0.1 with the hook for levels (F3.3), because the source diff
  rests on it. "Additional languages" is taken as every syntax other than
  Common Lisp, so M10 to M13 whole, with the definition language and free
  text. Level 2 for Common Lisp, which was part of v0.2, becomes the first
  feature of M14, and no version after v0.1 is numbered. And the
  milestones are renumbered in build order: merge is M7, the output
  targets M8 and the release M9, where they were M8, M9 and M7. M1 to M6
  and M10 to M13 keep their numbers and features.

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

## M7. Three-way merge

Part of v0.1 by Colin's decision (D3). The merge design is D4: merge the
two edit scripts.

### F7.1 Merge engine

- Merge two edit scripts made from one base: take the edits that don't
  overlap and report the ones that do, by the design chosen in D4.
- Represent conflicts as data and offer them through restarts.
- Fall back to text for parts that won't parse or that pass the node
  budget.

### F7.2 Conflicts in source

- Write a conflict into the source file with markers, keeping the
  formatting of everything around it.

### F7.3 Git merge driver

- Add a command that git can call as a merge driver, and document the
  configuration.

### F7.4 Merge properties

- Run as seeded trials: merging a change against an unchanged side gives
  the change; merging two identical changes gives one; edits that don't
  overlap merge without conflict.

## M8. HTML and CSS output, and level 1 on every output target

Part of v0.1 by Colin's decision (D3): all output formats. Level 1 for
Common Lisp is the only level in v0.1. Every later level and syntax brings
its own rendering in its own feature, by the rules in the introduction. The
readings behind this milestone are in D11.

### F8.1 One description of a diff for every output target

- Describe a diff once, from the edit script and its records: each change
  with its kind, its level, its group (the two ends of a move, the
  occurrences of one rename) and its record.
- Describe what a level set aside as equal in the same way, as a kind of
  its own, so a target can show it on request and never as a change.
- Move the marker tree, the text view and the ranges onto this description,
  so that a later level or target is added in one place.

### F8.2 Level 1 on the marker tree, the text view and the ranges

- Name the definition and the level compared at, at the head of every
  rendering.
- Show a move, a wrap and an unwrap as such, with the two ends of a move
  tied together.
- Level 1: show layout-only differences on request, as a kind of their own.
- Render source diffs as marker trees too, with trivia left out unless
  asked for, so the marker tree can show every level.
- Give every range its kind, level and group.

### F8.3 HTML output

- Render a diff as HTML from the description of F8.1, as a whole page or as
  a fragment to embed, inline or side by side.
- Mark every change as an element that carries its kind, level and record,
  and link the members of a group to each other.
- Show level 1 by the rules of F8.2.
- Escape all compared text, so that nothing in a compared file can act as
  markup or script in the page.

### F8.4 The stylesheet

- Ship a default stylesheet, embedded in a whole page or written as a file
  of its own.
- Document the class names as part of the API, so that a user can restyle
  the output without changing the library.

### F8.5 Checks on every output target

- Provide, for any definition and level, the check that a difference the
  level found shows on every output target as that level's kind, and never
  as a plain change.
- Check that every rendering names its definition and level.
- Check that the HTML is well formed, that compared text is escaped, and
  that the output is the same on every implementation.

### F8.6 Documentation

- Add the output targets, the HTML and CSS, and the table of what each
  level shows to the guide and the API reference.

## M9. v0.1

The release of M1 to M8: diff, patch, three-way merge and all four output
targets for Common Lisp, at level 1, with a merge and its conflicts shown
on all four output targets (F9.4, by Colin's amendment of D11).

By Colin's request of 2026-12-19, M9 also publishes HTML example pages,
separate for diffs and merges, "meaningful examples from the repo itself
to show structural diffs and merges in action over real source-code",
that "match the style and layout of the configured Jekyll theme". The
site uses the "minimal" theme, as cl-isaac, baphomet and protocol-phi do
(docs/_config.yml, set up with this plan change). M9 ends with a logo
(F9.5) and a tidy-up that moves the planning documents to notes/ (F9.6).

### F9.1 Documentation

- Write the README sections: what it is, a quick start, and what it does
  not do.
- Write a guide to the tree model, edit scripts, merge and rendering.
- Write the API reference with a docstring for every exported symbol.
- Publish HTML example pages of diffs under docs/examples/, one page per
  example, rendered by the library from real changes in this
  repository's own history, and link them from the guide and the API
  pages.
- Give each example page the site's own layout: the theme's default
  layout from its front matter, with the library's stylesheet, so the
  page reads as part of the site and the diff keeps its marks.
- Regenerate the example pages in CI and fail when they differ from the
  committed files, so they never drift from the code.

### F9.2 Coverage evidence

- Bring the suite to the standard of F1.3: every exported symbol tested,
  every branch reached or listed, and every deliberate break caught.
- Publish the coverage report and the list of breaks with the release.

### F9.3 Release readiness

- Check every result on the seven Lisps and record it in the README.
- Write the release notes and changelog for 0.1.0. Colin makes the tag.

### F9.4 A merge and its conflicts on every output target

Placed last in M9 by Colin's decision (D11, as amended).

- Describe a merge once, in the way F8.1 describes a diff: each edit taken
  from either side, with the side it came from, and each conflict with its
  base and both sides.
- Show that description on the marker tree, the text view, the ranges and
  HTML, with each conflict marked as such. In HTML, link the parts of a
  conflict to each other.
- Keep the git markers that M7 writes into the merged file as they are.
  The git command gets no switch for HTML.
- Extend the checks of F8.5 to merges: every conflict shows on every
  output target, the HTML is well formed with compared text escaped, and
  the output is the same on every implementation.
- Publish HTML example pages of merges beside the diff examples, by the
  rules of F9.1, from real commits of this repository. Where its history
  has no pair of commits that conflict, combine two real commits against
  their common base, and say on the page how the pair was chosen.
- Bring F9.1 to F9.3 up to date for it before Colin tags 0.1.0: the
  guide and API reference, the coverage evidence, and the results and
  release notes.

### F9.5 A logo

Placed at the end of M9 by Colin's request of 2026-12-19.

- Draw Colin's idea, a stylized lowercase delta in parentheses, after the
  lambda-in-parentheses logo used for Lisp, to convey "differential
  forms" without being confused with it, and two or three other designs
  beside it, as SVG and PNG like the logos of his other libraries. Colin
  chooses.
- Put the chosen logo on the site (the logo setting of
  docs/_config.yml) and in the README before Colin tags 0.1.0.

### F9.6 Release tidy-up

The last feature before Colin tags 0.1.0, in his words "Add it as F9.6",
modelled on cl-photonic's tidy-up commit (c34732e).

- Move PITCH.md, SURVEY.md and BUILD-PLAN.md to notes/, and write
  notes/build-history.md: which milestone built which package, with its
  features and version, and which features each page of the
  documentation covers.
- Take milestone, feature and decision numbers out of the README, the
  pages in docs/ and the docstrings. Point source comments at
  notes/BUILD-PLAN.md, and link notes/ from the README.
- Add a test that no docstring names a build-plan milestone, and a
  deliberate break that injects one.

## M10. Roadmap B1: the syntax definition language

The pitch calls this the largest design risk. It also carries the tables
for the semantic levels and the fallback declaration. Design it against
three syntaxes at once (Common Lisp, plain text and Markdown), as the pitch
suggests.

### F10.1 Lexical and structure rules

- Define lexical rules: the tokens, and which of them are trivia.
- Define structure rules as s-expressions in the style of a parsing
  expression grammar, with a source range on every node.
- Add the three line-oriented forms that text formats need (section 8).

### F10.2 Diff-facing declarations

- Declare atomic node kinds, keyed children, and unordered parents with
  the signature of their children.
- Declare embedded syntaxes, such as prose inside a comment.
- Declare the tables for each semantic level that applies to the syntax.
- Declare the fallback: which more primitive definition reads a region
  this one can't.
- Declare the names an output target uses for the syntax's node kinds and
  units, so that every target shows a new syntax with no code of its own.

### F10.3 The escape hatch

- Let any lexical or structure rule be a Lisp function with a fixed
  contract: given the input, a position and the definition's state, return
  a node and a new position, or fail. It must not evaluate the text it
  reads.
- Document that a definition is code, loaded only from systems the user
  installs and never from the files being compared.

### F10.4 The fallback chain

- Build in the `lines` and `tokens` definitions.
- Fall back per region, not per file, on the five conditions of section 8:
  unparsed, round trip broken, over budget, no better than primitive, and
  level not claimable.
- Record the definition, granularity, level and fallback reason on every
  result. Show them as a summary line and an optional tag on each hunk.
- Signal `diff-fallback` at each fallback, with a restart that picks
  another definition and a strict mode that makes any fallback an error.
- In a merge, use the same definition for both sides of a region.
- Show the record and every fallback on every output target, through the
  description of F8.1.

### F10.5 Common Lisp as the first definition

- Re-express the reader of M4 as the first syntax definition.
- Check that it gives the same trees as M4 over the test corpus.

### F10.6 Tests for definitions

- Provide, for any definition, the round-trip check and the checks that a
  region which can't be parsed still diffs, patches and merges, that every
  result carries its record, and that no result changes more text than the
  line diff of the same region.

## M11. Roadmap B2: free text, kept simple

Plain text, comments and docstrings, Markdown and LaTeX share one prose
model and differ only in their blocks and formatting marks. None aims at
conformance to UAX #29, CommonMark or TeX. The pitch guesses the structure
steps of plain text and comments are small, and those of Markdown and LaTeX
moderate.

### F11.1 The prose model

- Define block, sentence, phrase and word, with formatting as spans around
  words, each segmenter a replaceable function.
- Settle D6, so that segmentation is the same on every Lisp.

### F11.2 Plain text: structure, level 1, fallback and merge

- Read paragraphs separated by blank lines. A reflowed paragraph is no
  change and a moved paragraph is a move.
- Merge edits to different sentences of one paragraph.

### F11.3 Comments and docstrings: structure, level 1, fallback and merge

- Declare comment and docstring text as embedded prose on the Common Lisp
  definition, with comment leaders as trivia.

### F11.4 Markdown: structure, level 1, fallback and merge

- Recognise blocks by the marker a reader sees: heading, paragraph, list
  and list item, block quote, fenced code, indented code, thematic break,
  table row and link definition.
- Recognise the formatting spans: emphasis, strong, code span, link and
  image.
- Hand fenced code to the definition installed for its language.
- Treat whitespace that carries meaning as a real change (section 8).

### F11.5 LaTeX: structure, level 1, fallback and merge

- Recognise blocks: sectioning commands, environments by name, paragraphs
  and display math.
- Treat a command with one braced argument in running text as a formatting
  span, and inline math and unknown commands as atoms.

### F11.6 Level 2, spelling, for each text syntax

- Plain text and comments: Unicode normal form, quote styles, hyphen and
  dash, and letter case, each opt-in.
- Markdown: the equivalent spellings listed in the pitch's table.
- LaTeX: a short table of equivalent spellings, each opt-in.
- Show on every output target, on request, each respelling set aside in a
  text syntax.

### F11.7 Level 3, binding, where it applies

- Comments and docstrings: a mention of a name the code renames joins that
  rename. Level 3 does not apply to plain prose itself.
- Markdown: link labels with their definitions.
- LaTeX: `\label` with the `\ref` family, `\bibitem` with `\cite`, and a
  `\newcommand` name with its uses.
- Show a renamed name or label and its mentions on every output target as
  one rename.

### F11.8 Level 4, unit summaries

- Plain text: a summary per paragraph. Markdown: per section. LaTeX: per
  section and per environment.
- Show each unit summary on every output target, leading to the changes
  under it.

### F11.9 Level 5, rendering, as optional systems

- Add optional systems that compare rendered output, where a renderer or a
  TeX engine is available. Level 5 does not apply to plain prose.
- Show on every output target which regions are equal only once rendered,
  and name the program that rendered them.

## M12. Roadmap B3: other Lisp dialects

Scheme, Emacs Lisp, and Clojure with EDN, in the order of D7. Each should be
a short definition, mostly declarative. The pitch's notes on their syntax
are from memory and need checking first.

### F12.1 Structure, level 1, fallback and merge for each dialect

- Check the dialect's reader syntax at its source.
- Write the definition and run the definition tests of F10.6 on it.

### F12.2 Level 2, spelling, for each dialect

- Add the table of equivalent spellings for the dialect.
- Show on every output target, on request, each respelling set aside in
  the dialect.

### F12.3 Level 3, binding, for each dialect

- Add the dialect's binding forms, under the same rule on unknown macros
  as Common Lisp.
- Show a rename in the dialect on every output target as one rename, as
  for Common Lisp.

### F12.4 Level 4, a summary per definition

- Add the summary per definition for the dialect.
- Show each summary of a dialect's definition on every output target,
  leading to the changes under it.

### F12.5 Level 5, expansion, as optional systems

- Add an optional system that calls the dialect's own implementation.
- Show on every output target which of the dialect's forms are equal only
  after expansion, and name the implementation that expanded them.

## M13. Roadmap B4: other popular languages

Which languages and by which route is D8. Each language gets the levels
that apply to it. The pitch guesses each mainstream language is large if
written natively, and level 3 large for each.

### F13.1 Data formats

- Write native definitions for JSON and TOML, with key order handled
  through unordered parents.
- Add levels 2 and 4 for them. Levels 3 and 5 do not apply, except where a
  format has anchors and references.
- Show each level added for a data format on every output target, as the
  pitch's section 4 says for that level.

### F13.2 Optional tree-sitter bridge

- Add an optional system that turns tree-sitter parse trees into nodes,
  marked as not portable to every Lisp, if D8 says so.

### F13.3 The first mainstream language: structure, level 1, fallback and merge

- Write the definition for the language Colin picks, natively or over the
  bridge, and run the definition tests of F10.6 on it.

### F13.4 Levels 2 to 5 for that language

- Add level 2 (literal spellings, quote styles, redundant parentheses).
- Add level 3 (local names, by the language's scope rules).
- Add level 4 (a summary per function, class or method).
- Add level 5 only where the language has macros or a preprocessor.
- Show each level added for the language on every output target, as the
  pitch's section 4 says for that level.

## M14. Roadmap, depth: Common Lisp levels 2 to 5

Levels 1 to 4 never evaluate code and never call two things equal without
saying under which assumption. Level 2 was part of v0.2 until Colin's
decision D3 left the semantic levels to versions after v0.1.

### F14.1 Level 2, reader

- Treat equivalent spellings as equal, such as `'x` and `(quote x)`, `#'f`
  and `(function f)`, letter case of symbols, and number spellings.
- Resolve `#+` and `#-` against a named feature set.
- Track the package context from `in-package` and `defpackage` forms, read
  as data.
- Check level 2: text changed only by its rewrites compares as equal at
  level 2 and as changed at level 1, and the smallest change it must not
  hide still shows.
- Show on every output target, on request, spellings treated as equal as a
  kind of their own, name the feature set in use, and show the branch of
  `#+` or `#-` that it leaves out as inactive.

### F14.2 Level 3, binding

- Measure on real code how often the strict default can make a claim (D9).
- Add tables of which positions bind and which are evaluated, for the
  standard operators, extensible by the user.
- Report a consistent renaming of local variables and local functions as
  one rename in its scope.
- Show a rename on every output target as one change: its scope marked,
  every occurrence tied to it, and the old and new names given once. Where
  the level makes no claim, show the plain changes with the reason.

### F14.3 Level 4, a summary per definition

- Report per definition what changed: lambda list, docstring or body.
- Report a top-level rename with its call sites in the file as one change.
- Show each summary on every output target as one line per definition,
  leading to the changes under it.

### F14.4 Level 5, expansion, as an optional system

- Add a separate optional system that compares macroexpansions up to
  gensym names. It loads the code, so it is opt-in and built only when
  there is a user for it.
- Show on every output target which forms are equal only after expansion,
  and name the implementation that expanded them.

# Build history

How cl-structural-diff was built: the milestones of
[BUILD-PLAN.md](BUILD-PLAN.md), what each one added, and where its parts
are documented now. [PITCH.md](PITCH.md) is the approved pitch and
[SURVEY.md](SURVEY.md) the survey of prior art. These are records of the
build; the [documentation](../docs/index.md) describes the library as it
is.

Claude (Anthropic) wrote each milestone, and "the Phoeron" Colin J.E.
Lupton approved its plan and merged it.

| Milestone | What it added | Packages | Version | Pull request |
| --- | --- | --- | --- | --- |
| M1 | The system, the packages, the conditions, the test harness, the coverage and deliberate-break scripts, continuous integration | `conditions`, the test systems | 0.0.1 | #214 |
| M2 | The tree model and the in-memory front end | `nodes`, `in-memory` | 0.0.2 | #216 |
| M3 | Matching, edit scripts and the marker tree | `matching`, `edits`, `rendering` | 0.0.3 | #217 |
| M4 | The lossless source reader | `source` | 0.0.4 | #218 |
| M5 | The source diff, its text view and ranges, and the patch | `source-diff` | 0.0.5 | #219 |
| M6 | The git external diff | `git` | 0.0.6 | #220 |
| M7 | Three-way merge and the git merge driver | `merge` | 0.0.7 | #221 |
| M8 | One description of a diff for four output targets, and HTML with CSS | `rendering` | 0.0.8 | #222 |
| M9 | The release: a merge on the four output targets, the PowerShell launcher, CI on macOS and Windows, example pages, the logo and this tidy-up | `merge`, `rendering` | 0.1.0 | #224 |

Each package name above is short for `cl-structural-diff/` and the name.

## Features by page of the documentation

| Page | Features |
| --- | --- |
| [Conditions](../docs/conditions.md) | F1.1 |
| [Nodes](../docs/nodes.md) | F2.1, F2.3 |
| [The in-memory front end](../docs/in-memory.md) | F2.2 |
| [The source front end](../docs/source.md) | F4.1, F4.2 |
| [Matching](../docs/matching.md) | F3.1 |
| [Edits](../docs/edits.md) | F3.2, F3.3 |
| [Rendering](../docs/rendering.md) | F3.4, F5.2, F8.1, F8.2, F8.5 |
| [HTML](../docs/html.md) | F8.3, F8.4 |
| [The source diff](../docs/source-diff.md) | F5.1, F5.3 |
| [Three-way merge](../docs/merge.md) | F7.1, F7.2, F9.4 |
| [The git command](../docs/git.md) | F6.1, F7.3 |
| [Testing](../docs/testing.md) | F1.2, F1.3, F1.4, F2.4, F3.5, F4.3, F7.4, F9.2 |
| [Examples](../docs/examples/index.md) | F9.1, F9.4 |
| [README](../README.md), [CHANGELOG](../CHANGELOG.md) | F9.3, F9.5, F9.6 |

The decisions D1 to D12 are in [BUILD-PLAN.md](BUILD-PLAN.md#decisions-made),
under "Decisions made" and "Open decisions".

# cl-structural-diff

A planned portable library for structural diff, patch and three-way merge
in Common Lisp. It compares trees instead of lines: a reindented form is no
change, a wrapped form shows as a wrap, and a moved definition shows as a
move. It starts with Lisp code, read losslessly and never evaluated, and
works on in-memory s-expressions too. Edit scripts are plain data that can
be applied, inverted and applied in part. The roadmap adds three-way merge,
layered semantic comparison, and one syntax definition language that
extends the same core to free text, Markdown, LaTeX, other Lisp dialects
and other languages, with a fallback to more primitive diffs wherever a
structural one fails.

**Status: pitch only. No code yet.** The pitch is the starting point for
building the library later with Claude Code.

- [PITCH.md](PITCH.md): the approved pitch, with the design, scope,
  portability approach and assumptions.
- [BUILD-PLAN.md](BUILD-PLAN.md): the implementation plan as milestones,
  features and tasks.
- [SURVEY.md](SURVEY.md): the novelty survey (metadata only) of prior art
  in Common Lisp and other languages.

The library's test suite will be independent, with no dependencies: it
won't use a test framework or any other library, because cl-falsify is to
depend on this library.

## About this library

The pitch, survey and build plan were written by Claude (Anthropic).
"the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com> approved the
idea and maintains the project.

## License

MIT. See [LICENSE](LICENSE).

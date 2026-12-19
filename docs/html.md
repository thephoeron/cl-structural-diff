# HTML

Package `cl-structural-diff/rendering`. The top-level package
`cl-structural-diff` exports the same symbols.

`render-html` shows a diff of source as HTML with CSS: a whole page, or a
fragment to put in a page of your own. It is made from the same
[description](rendering.md#describe-diff) as the other output targets, so
it shows the same changes as the text view, with the same options. It has
no JavaScript. All compared text is escaped.

```lisp
(render-html "(f (g x) y)" (diff-source "(f (g x) y)" "(f y (g x))") :page nil)
```

gives this fragment (the long lines are kept whole):

```html
<div class="csd-diff csd-inline" data-definition="common-lisp" data-level="1">
<p class="csd-head">Compared as Common Lisp at level 1 (layout): 1 move.</p>
<div class="csd-hunk"><p class="csd-hunk-head">@@ -1,1 +1,1 @@</p><pre class="csd-text">(f <ins class="csd-change csd-move-to csd-kind-move" id="csd-c2-to" data-change="2" data-kind="move" data-level="1" data-group="move-1" data-definition="common-lisp"><a class="csd-link" href="#csd-c2-from" data-label="1"></a>y</ins> (g x) <del class="csd-change csd-move-from csd-kind-move" id="csd-c2-from" data-change="2" data-kind="move" data-level="1" data-group="move-1" data-definition="common-lisp"><a class="csd-link" href="#csd-c2-to" data-label="1"></a>y</del>)</pre></div>
</div>
```

The move is change 2, because change 1 is the space put in after `y`, a
change of layout that is shown only when asked for.

## render-html

Function. `(render-html base script &key (style :inline) (context 3) layout (page t) (stylesheet t) title (id-prefix "csd") stream)`

Shows `script`, an edit script or a list of edits, on the source `base`,
a string or a tree [`read-source`](source.md#read-source) made, as HTML.
With `stream`, it writes to it and returns `nil`; without, it returns the
HTML as a string.

- `page` true gives a whole page: a doctype, a head with the title, the
  stylesheet, and the diff in the body. `page` `nil` gives the diff alone,
  a `div` of class `csd-diff`, to embed.
- `title` is the page's title, `cl-structural-diff` when it is `nil`.
- `stylesheet` `t` puts the default stylesheet in the page, a string
  links the page to the stylesheet at that address, and `nil` leaves it
  out. A fragment has none: use `write-stylesheet` or your own.
- `style`, `context` and `layout` are as
  [`render-source-diff`](rendering.md#render-source-diff) takes them.
  `:inline` gives a `pre` for each hunk, under a paragraph with its
  `@@` header when `context` is a number. `:side-by-side` gives a table
  with a row for each line, the base on the left and the target on the
  right.
- `id-prefix` starts every id, so two diffs can share a page.

The first paragraph, of class `csd-head`, names the definition and the
level and counts the changes, as the first line of the text view does.

An error of type `edit-error` is signalled when the edits don't fit
`base`, and one of type `structural-diff-type-error` when `base` is not
source or an argument is of the wrong type.

## The elements

Each change is a `del` element on the base side or an `ins` element on
the target side. A change that is in both, such as a move, is one of each.

| Attribute | Value |
| --- | --- |
| `class` | `csd-change`, the mark's class from the table below, and `csd-kind-` with the change's kind |
| `id` | on the first element of each change: `csd-c` and its number, with `-from` or `-to` for the two ends of a move |
| `data-change` | the number of the change |
| `data-kind` | its kind: `insert`, `delete`, `replace`, `move`, `wrap`, `unwrap`, `comment` or `layout` |
| `data-level` | the semantic level it was found at |
| `data-group` | for a move, a wrap or an unwrap: `move-1`, `wrap-1` or `unwrap-1`, numbered as the text view numbers them |
| `data-definition` | the definition the diff was made with, such as `common-lisp` |
| `data-fallback` | when the diff fell back to a simpler one, how |

The two ends of a move each start with an empty link, of class
`csd-link`, to the other end. Its `data-label` is the move's number, which
the default stylesheet shows.

| Class | On | Means |
| --- | --- | --- |
| `csd-diff` | the `div` around it all, with `csd-inline` or `csd-side-by-side` | the diff |
| `csd-head` | a `p` | the line that names the definition and the level |
| `csd-hunk` | a `div` | one hunk of the inline view |
| `csd-hunk-head` | a `p`, or a table row | a hunk's `@@` header |
| `csd-text` | a `pre` | the text of a hunk |
| `csd-side-by-side` | the `table` | the side-by-side view |
| `csd-base`, `csd-target` | a `td` | the base side and the target side of a row |
| `csd-change` | every change's element | a change |
| `csd-delete` | a `del` | deleted text, and the old text of a replace or a comment |
| `csd-insert` | an `ins` | inserted text, and the new text of a replace or a comment |
| `csd-move-from` | a `del` | where a move takes text from |
| `csd-move-to` | an `ins` | where a move lands |
| `csd-wrap` | an `ins` | the own text of a node a wrap puts around others |
| `csd-unwrap` | a `del` | the own text of a node an unwrap takes away |
| `csd-layout` | a `del` or an `ins` | white space that changed, only when `layout` is true |
| `csd-link` | an `a` | the link from one end of a move to the other |

## A merge

[`render-merge-html`](merge.md#render-merge-html) shows a merge with the
same elements and classes, in a `div` of the classes `csd-diff`,
`csd-merge` and `csd-inline`. Each change's element also has
`data-side`: `ours`, `theirs` or `both`, which the default stylesheet
shows as a small raised word after it. Each conflict is three `span`
elements, one after the other:

| Class | `id` | Holds |
| --- | --- | --- |
| `csd-conflict csd-conflict-kept` | `csd-x1-kept` | the lines the merge keeps there, the base |
| `csd-conflict csd-conflict-ours` | `csd-x1-ours` | our lines |
| `csd-conflict csd-conflict-theirs` | `csd-x1-theirs` | their lines |

The `1` is the conflict's number, and each `span` has it in
`data-conflict` too. Each `span` starts with a link of class
`csd-conflict-label`, whose text is the label of the text view (`[?1
kept`, `|?1 ours` or `|?1 theirs`) and which goes to the next part. The
last part ends with the label `?1]`, a link back to the first. The ids
start with `id-prefix` like every other id.

## Escaping

All compared text is escaped: `&`, `<`, `>`, `"` and `'` as character
references, and every control character but tab and line feed, a carriage
return included, as `&#xN;`, so that the page keeps it. The title, a
stylesheet's address and the name of the definition are escaped the same
way. The other attributes hold only numbers and the names of keywords.

## html-stylesheet and write-stylesheet

Functions. `(html-stylesheet)` returns the default stylesheet as a string
of CSS. `(write-stylesheet pathname)` writes it to the file `pathname`,
replacing it if it exists, and returns `pathname`. The file is written as
text, so its line ends are those the Lisp writes on its system: CR LF on
LispWorks for Windows, for one.

The default stylesheet has light colours, and dark ones when the reader's
system asks for them (`prefers-color-scheme: dark`). Deleted text is red
and struck through, inserted text green, moves blue with their number
raised before them, wraps and unwraps purple, layout yellow, and the
parts of a conflict orange, each with its label in bold. It is
ASCII, so the file reads the same in any encoding.

## Limits

- HTML is for source. A diff of trees of the in-memory front end shows
  through the [marker tree](rendering.md#render-markers).
- The page needs no script, so there is nothing to fold hunks or follow
  moves but the links.

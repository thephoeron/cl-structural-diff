# The git command

Package `cl-structural-diff/git`. The top-level package
`cl-structural-diff` exports the same symbols.

`bin/cl-structural-diff-git` is a command that git can call as an external
diff for Lisp files, and that git difftool can call with two files. It
shows each changed file as the [source diff](source-diff.md) shows it: the
old text with the changes marked, in hunks, under a header in git's form.
With `--merge` it is a [merge driver](#the-merge-driver) that merges Lisp
files as [`merge-source`](merge.md#merge-source) does.

```text
$ git show --ext-diff --format= HEAD
diff --git a/a.lisp b/a.lisp
index 95e0041..f23e029 100644
--- a/a.lisp
+++ b/a.lisp
Compared as Common Lisp at level 1 (layout): 1 replacement and 1 move.
@@ -1,4 +1,4 @@
{>1 (defun g () 2)>}

(defun f (x)
  (+ x [-1-]{+2+}))

[<1 (defun g () 2)<]
```

The first line after the header names the definition and the level and
counts the changes. `(defun g () 2)` moved above `f` (move 1), and in `f`
the `1` became `2`. The marks are those of the
[text view](rendering.md#render-source-diff): `[-x-]` deleted, `{+x+}`
inserted, `[<1 x<]` where move 1 takes `x` from and `{>1 x>}` where it
lands.

The output is for reading. It is not a patch that `git apply` takes.

## Setting it up

The command is in `bin/`, in the library's folder, and it needs a Common
Lisp, SBCL unless you choose another. It loads the library from the folder
it is in, with ASDF, each time git calls it. The first call compiles the
library.

1. Give your Lisp files the diff attribute `lisp`, in the repository's
   `.gitattributes` or in your own attributes file
   (`core.attributesFile`):

   ```text
   *.lisp diff=lisp
   *.asd diff=lisp
   ```

2. Tell git what the driver `lisp` runs, for one repository or for all
   (`--global`), with the path of your checkout:

   ```sh
   git config --global diff.lisp.command /path/to/cl-structural-diff/bin/cl-structural-diff-git
   ```

### With Quicklisp's copy

Quicklisp installs the launcher without its executable mark, so git, which
runs it as a program, stops with "Permission denied". Put `sh` in front of
its path, for the diff command, difftool and the merge driver alike:

```sh
git config --global diff.lisp.command "sh /path/to/bin/cl-structural-diff-git"
```

This gives the folder to write in place of `/path/to/bin/`:

```lisp
(asdf:system-relative-pathname "cl-structural-diff" "bin/")
```

The folder's name has the date of the Quicklisp release in it, so set the
command again after an update brings a new release. A checkout of the
repository keeps its path, and its launcher is executable. PowerShell on
Windows doesn't need the mark.

### Using it

`git diff` then uses the command for those files. `git log -p` and
`git show` use it only with `--ext-diff`:

```sh
git diff
git log -p --ext-diff
git show --ext-diff HEAD
```

`git diff --no-ext-diff` shows git's own diff again. Files without the
attribute keep git's own diff.

### Options

Options go in the configured command, before the words git adds:

```sh
git config --global diff.lisp.command \
  "/path/to/cl-structural-diff/bin/cl-structural-diff-git --side-by-side --colour"
```

| Option | Meaning |
| --- | --- |
| `--inline` | The old text with the changes marked. The default. |
| `--side-by-side` | The old text and the new in two columns. |
| `--colour`, `--color` | ANSI colours in place of the brackets: red deleted, green inserted, cyan moved. |
| `--layout` | Mark changes of white space too. |
| `--context N` | Show `N` lines around each change. 3 unless given. |
| `--width N` | The width of the two columns together, from 5 up. 160 unless given. |
| `--help` | Show the usage. |
| `--` | End the options. |

Colour is off unless asked for, because the command can't tell whether git
writes its output to a terminal. With colour, a pager needs to pass the
colours on, as `less -R` does.

### git difftool

git difftool calls its command with the old file and the new one, and the
command takes that form too:

```sh
git config --global difftool.lisp.cmd \
  '/path/to/cl-structural-diff/bin/cl-structural-diff-git "$LOCAL" "$REMOTE"'
git difftool -y -t lisp HEAD~1 HEAD
```

or, without the configuration, `git difftool -y -x
/path/to/cl-structural-diff/bin/cl-structural-diff-git`. The header is
then the two file names that git difftool passes, which are temporary
files. Where a file also has the attribute `lisp` and the driver is set
up, git difftool goes through the driver instead, so the output is the
same as `git diff`'s. That was seen with git 2.43.

### Choosing a Lisp

Two environment variables choose the Lisp:

- `CL_STRUCTURAL_DIFF_LISP`: `sbcl` (the default), `ccl`, `ecl`, `abcl`,
  `clasp`, `clisp`, `cmucl` or `lispworks`.
- `CL_STRUCTURAL_DIFF_LISP_PROGRAM`: the command that starts it, which
  may be several words, such as `java -jar /opt/abcl/abcl.jar`. Its
  default is `sbcl`, `ccl`, `ecl`, `abcl`, `clasp`, `clisp`, `lisp` or
  `lispworks`.

```sh
export CL_STRUCTURAL_DIFF_LISP=ccl
export CL_STRUCTURAL_DIFF_LISP_PROGRAM=/opt/ccl/lx86cl64
```

The command is a POSIX shell script. It starts LispWorks with `-init -
-siteinit - -build`, which loads no init file and quits when the file is
loaded. It passes git's words to the Lisp in
the environment, and takes back what the Lisp printed in files, so that
nothing a Lisp prints while it starts reaches git.

### On Windows

On Windows the command is `bin/cl-structural-diff-git.ps1`, a PowerShell
script that does the same. It runs in Windows PowerShell 5.1, which comes
with Windows, and in PowerShell 7. git for Windows runs a configured
command through its own shell, so the command names PowerShell, and the
path of the checkout is written with forward slashes:

```sh
git config --global diff.lisp.command \
  "powershell -NoProfile -ExecutionPolicy Bypass -File C:/path/to/cl-structural-diff/bin/cl-structural-diff-git.ps1"
git config --global merge.lisp.driver \
  "powershell -NoProfile -ExecutionPolicy Bypass -File C:/path/to/cl-structural-diff/bin/cl-structural-diff-git.ps1 --merge %O %A %B %L %P %S %X %Y"
```

Use `pwsh` in place of `powershell` for PowerShell 7. `-ExecutionPolicy
Bypass` lets the script run where the policy would stop scripts that are
not signed; it holds for this one call only. The attributes are the same
as above.

The two environment variables are the same, except that
`CL_STRUCTURAL_DIFF_LISP_PROGRAM` is one program, a file name or a path,
which may have spaces in it. With LispWorks 8.1 on the `PATH`:

```powershell
$env:CL_STRUCTURAL_DIFF_LISP = 'lispworks'
$env:CL_STRUCTURAL_DIFF_LISP_PROGRAM = 'lw81.exe'
```

or, to keep them, set them in the system settings for environment
variables. git for Windows names a file that doesn't exist on a side
`nul`, where git elsewhere writes `/dev/null`; the command takes either.

To check the launcher on a Windows computer with its Lisp, run
`tests/tools/launcher-check.ps1` from the top of the checkout:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/tools/launcher-check.ps1
```

It starts the launcher as git does, in Windows PowerShell and in
PowerShell 7 where each is installed, with LispWorks (`lw81.exe`) unless
`-Lisp` and `-Program` name another Lisp, as in
`-Lisp sbcl -Program sbcl`. `-Shell powershell` or `-Shell pwsh` picks
one PowerShell. It checks the diff of two fixtures, the diff of a
rename with git's words, and the merge driver with its one conflict, and
compares line by line, so CR LF and LF read alike. It prints PASS or FAIL
for each check, with the lines that differ, and ends with
`LAUNCHER-CHECK-PASSED` and status 0 or `LAUNCHER-CHECK-FAILED` and
status 1. Continuous integration runs it with SBCL.

## What it prints

For a file git calls it on, the command prints:

1. `diff --git a/<path> b/<path>`, with the new path after a rename.
2. git's lines about modes and hashes: `new file mode`, `deleted file
   mode`, `old mode` and `new mode`, and `index <old>..<new>`, with the
   mode when it didn't change. After a rename or a copy, git passes its own
   lines (similarity, `rename from`, `rename to`, `index`), and the
   command prints those.
3. If the contents changed, `--- a/<path>` and `+++ b/<path>`, with
   `/dev/null` for a side that doesn't exist, and then the diff: a line
   that names the definition and the level and counts the changes, and
   the hunks.

The diff is the source diff in hunks, with its options. Four cases are
shown otherwise. The first three are more primitive diffs, and each
signals [`diff-fallback`](conditions.md#diff-fallback) from
`:common-lisp`:

| Case | Shown as | Reason, and what it falls back to |
| --- | --- | --- |
| A side has a NUL octet in its first 8000 octets | `Binary files a/<path> and b/<path> differ`, as git writes it | `:binary`, to `:binary` |
| A side is not UTF-8 | `Not UTF-8, so this compares lines.` and a diff of lines, each octet read as one character | `:not-utf-8`, to `:lines` |
| The structural diff signals an error | `The structural diff failed (<type of the error>), so this compares lines.` and a diff of lines | `:error`, to `:lines` |
| Only white space changed, and `--layout` was not given | `Only white space changed.` | none: this is the source diff's answer |

The diff of lines is in the form of `diff -u`: lines kept start with a
space, deleted with `-` and inserted with `+`, in hunks headed
`@@ -line,count +line,count @@`, with `\ No newline at end of file` after
a last line without a line feed. Past four million cells in its table it
stops looking for lines in common inside the part that differs, and shows
that part deleted and inserted whole.

For an unmerged path git's manual says it calls the command with the path
alone, and the command then prints `* Unmerged path <path>`. git 2.43 was
seen to print that line itself in `git diff --cached`.

The exit status is 0 whenever the command printed a diff, even when the
files differ, because git stops at any other status ("external diff
died"). It is 2 when the words are wrong or a file can't be read, with the
reason on standard error, and 3 when the Lisp stopped before the diff was
made, with what the Lisp printed.

## git-diff

Function. `(git-diff words &key (stream *standard-output*) (error-stream *error-output*) (path-parser #'pathname))`

What the command does with its words, as a function: it writes the diff
of one path to `stream` and returns the exit status, 0 or 2.

- `words` is a list of strings: the options, and then git's 7 words for a
  path that was added, deleted or changed (`path old-file old-hex
  old-mode new-file new-hex new-mode`), 9 for a rename or copy (the new
  path and git's own lines added), 1 for an unmerged path, or git
  difftool's 2 (`old-file new-file`). A file named `/dev/null` is a side
  that doesn't exist, on any system.
- `error-stream` gets the reason for a status of 2. After a mistake in the
  words the usage follows it.
- `path-parser` makes a pathname of a file's name. The launcher passes
  one that reads the name as the system writes it.

```lisp
(cl-structural-diff:git-diff (list "old.lisp" "new.lisp"))
;; prints
;;   --- old.lisp
;;   +++ new.lisp
;;   Compared as Common Lisp at level 1 (layout): 1 replacement.
;;   @@ -1,3 +1,3 @@
;;   (defun f (x)
;;     ;; Add one.
;;     (+ x [-1-]{+2+}))
;; => 0
```

## The merge driver

When a merge, rebase or cherry-pick changes one file on both sides, git
merges the lines of the file. A merge driver does it in place of git:
`cl-structural-diff-git --merge` merges the two versions of a Lisp file
with [`merge-source`](merge.md#merge-source), so that a change on one side
and a move or a change of layout on the other merge cleanly where lines
would conflict.

1. Give your Lisp files the merge attribute `lisp`:

   ```text
   *.lisp merge=lisp
   *.asd merge=lisp
   ```

   With the diff attribute too, a line reads `*.lisp diff=lisp merge=lisp`.

2. Tell git what the driver runs:

   ```sh
   git config --global merge.lisp.name "Common Lisp source"
   git config --global merge.lisp.driver \
     "/path/to/cl-structural-diff/bin/cl-structural-diff-git --merge %O %A %B %L %P %S %X %Y"
   ```

Git replaces `%O`, `%A` and `%B` with the files of the base, ours and
theirs, `%L` with the length of the conflict markers and `%P` with the
path. From version 2.44 it replaces `%S`, `%X` and `%Y` with the labels of
the base, ours and theirs, which then name the markers; git 2.56.1 was
seen to pass the branch merged as theirs. git before 2.44 passes `%S`,
`%X` and `%Y` as they are, and the driver then uses the labels `base`,
`ours` and `theirs`.

The driver writes the merged text over our file. Its exit status is 0 for
a clean merge and 1 when it wrote conflict markers, which git then shows
as a conflict to resolve. It is 2 for a mistake in the words or a file it
can't read or write, and 3 when the Lisp stopped before the merge was
made; git takes any status but 0 as a conflict, and keeps our file as it
was.

| Option | Meaning |
| --- | --- |
| `--diff3` | Show the base's lines in each conflict too, between `\|\|\|\|\|\|\|` and `=======`. git doesn't pass its own `merge.conflictStyle` to a driver, so it is an option here. |
| `--help` | Show the usage. |
| `--` | End the options. |

Three cases are merged more primitively, each with a
[`diff-fallback`](conditions.md#diff-fallback) from `:common-lisp`:

| Case | What the driver does | Reason, and what it falls back to |
| --- | --- | --- |
| A side has a NUL octet in its first 8000 octets | Keeps our file as it is, says so on standard error, and exits with 1, as git does for a binary file | `:binary`, to `:binary` |
| A side is not UTF-8 | Merges the lines as `diff3` does, each octet read as one character, and writes the octets back as they were | `:not-utf-8`, to `:lines` |
| The structural merge signals an error | Merges the lines as `diff3` does | `:error`, to `:lines` |

To merge three files by hand, run the command on them, with a copy of
ours, which it writes over:

```sh
cp ours.lisp merged.lisp
bin/cl-structural-diff-git --merge base.lisp merged.lisp theirs.lisp
```

## git-merge

Function. `(git-merge words &key (stream *standard-output*) (error-stream *error-output*) (path-parser #'pathname))`

What the command does with the words after `--merge`, as a function: it
merges three files, writes the result over the second, and returns the
exit status, 0, 1 or 2.

- `words` is a list of strings: the options, and then git's words: the
  files of the base, ours and theirs, and optionally the marker size, the
  path and the three labels, 3 to 8 words in all.
- `stream` gets the usage for `--help`. `error-stream` gets the reason for
  a status of 2, with the usage after a mistake in the words, and the
  line about a binary file.
- `path-parser` makes a pathname of a file's name.

```lisp
(cl-structural-diff:git-merge (list "base.lisp" "ours.lisp" "theirs.lisp" "7" "a.lisp"
                                    "base" "HEAD" "topic"))
;; => 0 for a clean merge, written over ours.lisp
```

## Limits

- Each call starts a Lisp and loads the library: about 0.3 seconds a file
  with SBCL 2.6.11 on the machine the tests ran on.
- The words git passes were checked with git 2.43 (its manual page and a
  run) and with git 2.56.1 (the git of continuous integration, under
  [tests/tools/git-check.lisp](testing.md)). The 9 words of a rename are
  not in git 2.43's manual; both versions pass them.
- The hashes in the `index` line are the first 7 digits of those git
  passes. For a file in the work tree git passes zeros.
- Paths are printed as git passes them, without the quoting git gives a
  path with unusual characters.
- Continuous integration checks the shell script on Linux with seven
  Lisps, and with SBCL on macOS, and the PowerShell script with SBCL on
  Windows, in both Windows PowerShell and PowerShell 7. Neither script is
  checked with LispWorks there.
- A comment before a form is part of that form, as in the source diff.
  When a form moves to the top of a file, the comments that start the
  file show as inserted inside the move and deleted where they were.
- The merge driver was checked under `git merge`, by
  [tests/tools/git-check.lisp](testing.md), with git 2.43 on Linux, and
  in continuous integration with git 2.56.1 on Linux and the git of the
  macOS and Windows runners. git 2.56.1 filled `%Y` with the
  branch merged, and git 2.43 passed `%S`, `%X` and `%Y` as they are.
- Each file git merges starts a Lisp, as for the diff.

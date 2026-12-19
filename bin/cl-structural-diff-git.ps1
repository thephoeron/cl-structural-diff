# bin/cl-structural-diff-git.ps1

# Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
# author, and "the Phoeron" Colin J.E. Lupton, maintainer.
# Released under the MIT License. See cl-structural-diff/LICENSE for more
# information.

# bin/cl-structural-diff-git for Windows, in PowerShell: the command git
# calls as an external diff, git difftool's command, and, with --merge as
# its first word, the command git calls as a merge driver.  It starts a
# Lisp on bin/git-diff.lisp, which loads cl-structural-diff from this
# checkout and calls GIT-DIFF, or GIT-MERGE, with this command's words.
# It runs in Windows PowerShell 5.1 and in PowerShell 7.  See docs/git.md
# for the git configuration, which names it as
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:/path/to/cl-structural-diff/bin/cl-structural-diff-git.ps1
#
#   CL_STRUCTURAL_DIFF_LISP          which Lisp: sbcl (the default), ccl,
#                                    ecl, abcl, clasp, clisp, cmucl or
#                                    lispworks
#   CL_STRUCTURAL_DIFF_LISP_PROGRAM  the program that starts it, one file
#                                    name, which may have spaces in it (by
#                                    default sbcl, ccl, ecl, abcl, clasp,
#                                    clisp, lisp or lispworks, found on
#                                    the PATH)
#
# The words go to the Lisp in the environment, one variable each, and
# what it prints comes back in files, so that no Lisp's own handling of a
# command line, or anything it prints while it starts, can change them.
# The output is copied to standard output octet for octet.  The exit
# status is as bin/cl-structural-diff-git's: GIT-DIFF's or GIT-MERGE's,
# and 3 when the Lisp stopped before the function returned, with what the
# Lisp printed shown on standard error.

$ErrorActionPreference = 'Stop'

$home_directory = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

$lisp = $env:CL_STRUCTURAL_DIFF_LISP
if (-not $lisp) { $lisp = 'sbcl' }
$defaults = @{ sbcl = 'sbcl'; ccl = 'ccl'; ecl = 'ecl'; abcl = 'abcl'; clasp = 'clasp';
               clisp = 'clisp'; cmucl = 'lisp'; lispworks = 'lispworks' }
if (-not $defaults.ContainsKey($lisp)) {
  [Console]::Error.WriteLine("cl-structural-diff-git: CL_STRUCTURAL_DIFF_LISP is $lisp, not one of sbcl, ccl, ecl, abcl, clasp, clisp, cmucl or lispworks.")
  exit 2
}
$program = $env:CL_STRUCTURAL_DIFF_LISP_PROGRAM
if (-not $program) { $program = $defaults[$lisp] }

$work = Join-Path ([System.IO.Path]::GetTempPath()) ('cl-structural-diff-git.' + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null

$status = 3
try {
  $env:CL_STRUCTURAL_DIFF_ARGC = [string]$args.Count
  for ($i = 0; $i -lt $args.Count; $i++) {
    [Environment]::SetEnvironmentVariable("CL_STRUCTURAL_DIFF_ARG_$($i + 1)", [string]$args[$i], 'Process')
  }
  $env:CL_STRUCTURAL_DIFF_HOME = $home_directory
  $env:CL_STRUCTURAL_DIFF_OUTPUT = Join-Path $work 'output'
  $env:CL_STRUCTURAL_DIFF_ERRORS = Join-Path $work 'errors'
  $env:CL_STRUCTURAL_DIFF_STATUS = Join-Path $work 'status'

  $file = Join-Path (Join-Path $home_directory 'bin') 'git-diff.lisp'
  $options = switch ($lisp) {
    'sbcl'      { @('--script', $file) }
    'ccl'       { @('--no-init', '--batch', '--load', $file) }
    'ecl'       { @('--norc', '--eval', '(setf *load-verbose* nil)', '--load', $file) }
    'abcl'      { @('--noinit', '--noinform', '--batch', '--load', $file) }
    'clasp'     { @('--norc', '--non-interactive', '--load', $file) }
    'clisp'     { @('-norc', '-q', '-q', '-on-error', 'exit', $file) }
    'cmucl'     { @('-noinit', '-batch', '-quiet', '-load', $file) }
    'lispworks' { @('-init', '-', '-siteinit', '-', '-build', $file) }
  }

  # The Lisp's own output, and anything it reads, go to and come from
  # files, as /dev/null and the log do in the sh launcher.
  $log = Join-Path $work 'log'
  $nothing = Join-Path $work 'input'
  New-Item -ItemType File -Path $nothing | Out-Null
  $quoted = $options | ForEach-Object {
    if ($_ -match '[\s"]') { '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"' } else { $_ }
  }
  $process = Start-Process -FilePath $program -ArgumentList ($quoted -join ' ') -NoNewWindow -Wait -PassThru `
                           -RedirectStandardInput $nothing -RedirectStandardOutput $log `
                           -RedirectStandardError (Join-Path $work 'log-errors')

  $status_file = Join-Path $work 'status'
  if (Test-Path -LiteralPath $status_file) {
    foreach ($pair in @(@('output', [Console]::OpenStandardOutput()), @('errors', [Console]::OpenStandardError()))) {
      $path = Join-Path $work $pair[0]
      if (Test-Path -LiteralPath $path) {
        $octets = [System.IO.File]::ReadAllBytes($path)
        $pair[1].Write($octets, 0, $octets.Length)
        $pair[1].Flush()
      }
    }
    $status = [int](([System.IO.File]::ReadAllText($status_file)).Trim())
  } else {
    $stream = [Console]::OpenStandardError()
    $head = [System.Text.Encoding]::UTF8.GetBytes("cl-structural-diff-git: $lisp stopped before it finished. What it printed:`n")
    $stream.Write($head, 0, $head.Length)
    foreach ($name in @('log', 'log-errors')) {
      $path = Join-Path $work $name
      if (Test-Path -LiteralPath $path) {
        $octets = [System.IO.File]::ReadAllBytes($path)
        $stream.Write($octets, 0, $octets.Length)
      }
    }
    $stream.Flush()
    $status = 3
  }
} catch {
  [Console]::Error.WriteLine("cl-structural-diff-git: $($_.Exception.Message)")
  $status = 3
} finally {
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
exit $status

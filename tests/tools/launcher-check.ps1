# tests/tools/launcher-check.ps1

# Copyright (c) 2026 the cl-structural-diff authors: Claude (Anthropic),
# author, and "the Phoeron" Colin J.E. Lupton, maintainer.
# Released under the MIT License. See cl-structural-diff/LICENSE for more
# information.

# Checks the PowerShell launcher, bin/cl-structural-diff-git.ps1, with a
# Lisp on this computer, the way git starts it: as a diff of two files, as
# a diff with git's words for a rename, and as a merge driver.  From the
# top of the checkout:
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests/tools/launcher-check.ps1
#
# with these options:
#
#   -Lisp      which Lisp the launcher starts: lispworks (the default),
#              sbcl, ccl, ecl, abcl, clasp, clisp or cmucl
#   -Program   the program that starts it (lw81.exe by default)
#   -Shell     which PowerShell starts the launcher: powershell (Windows
#              PowerShell 5.1), pwsh (PowerShell 7), or both (the
#              default: each of the two that is installed)
#
# It prints PASS or FAIL for each check, with the lines that differ when
# one fails, and then LAUNCHER-CHECK-PASSED with exit status 0, or
# LAUNCHER-CHECK-FAILED with exit status 1.  It compares line by line, so
# CR LF and LF read alike.  It writes only in a folder of its own under
# the system's folder for temporary files, and removes it.
#
# The other scripts in tests/tools/ are Common Lisp and run on SBCL.  This
# one is PowerShell because what it checks is a PowerShell script started
# from PowerShell, and it needs no Lisp but the one the launcher starts.

param(
  [string]$Lisp = 'lispworks',
  [string]$Program = 'lw81.exe',
  [ValidateSet('powershell', 'pwsh', 'both')]
  [string]$Shell = 'both'
)

$ErrorActionPreference = 'Stop'

$checkout = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path))
$launcher = Join-Path (Join-Path $checkout 'bin') 'cl-structural-diff-git.ps1'
$fixtures = Join-Path $checkout (Join-Path 'tests' 'fixtures')

function Fixture([string]$name) { Join-Path $fixtures $name }

# A word for a Windows command line, quoted as the launcher quotes them.
function Quote([string]$word) {
  if ($word -eq '') { return '""' }
  if ($word -match '[\s"]') { return '"' + ($word -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"' }
  $word
}

# The lines of TEXT, with CR LF, CR alone and LF all ending a line.
function Lines-Of([string]$text) {
  if ($text -eq '') { return ,@() }
  $parts = $text -split "`r`n|`r|`n"
  if ($text -match "(`r`n|`r|`n)$") { $parts = $parts[0..($parts.Count - 2)] }
  ,@($parts)
}

# Runs the launcher in SHELL with WORDS, and returns its status and what it
# printed on standard output, read as UTF-8 from its octets.  What it
# prints on standard error goes to this console.
function Run-Launcher([string]$shell, [string[]]$words) {
  $info = New-Object System.Diagnostics.ProcessStartInfo
  $info.FileName = $shell
  $all = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $launcher) + $words
  $info.Arguments = ($all | ForEach-Object { Quote $_ }) -join ' '
  $info.UseShellExecute = $false
  $info.RedirectStandardOutput = $true
  $info.WorkingDirectory = $checkout
  $process = [System.Diagnostics.Process]::Start($info)
  $buffer = New-Object System.IO.MemoryStream
  $process.StandardOutput.BaseStream.CopyTo($buffer)
  $process.WaitForExit()
  $text = [System.Text.Encoding]::UTF8.GetString($buffer.ToArray())
  @{ Status = $process.ExitCode; Text = $text }
}

$script:failed = 0

# Reports a check named NAME: it passes when the lines of ACTUAL are those
# of EXPECTED, and OK, when given, is true.
function Report([string]$name, [string]$expected, [string]$actual, $ok = $true, [string]$note = '') {
  $want = Lines-Of $expected
  $got = Lines-Of $actual
  $same = ($want.Count -eq $got.Count)
  if ($same) {
    for ($i = 0; $i -lt $want.Count; $i++) {
      if ($want[$i] -cne $got[$i]) { $same = $false; break }
    }
  }
  if ($same -and $ok) {
    Write-Output "PASS $name"
  } else {
    $script:failed++
    Write-Output "FAIL $name"
    if ($note) { Write-Output "     $note" }
    if (-not $same) {
      $count = [Math]::Max($want.Count, $got.Count)
      for ($i = 0; $i -lt $count; $i++) {
        $w = if ($i -lt $want.Count) { $want[$i] } else { $null }
        $g = if ($i -lt $got.Count) { $got[$i] } else { $null }
        if ($w -cne $g) {
          Write-Output "     line $($i + 1): expected: $w"
          Write-Output "     line $($i + 1): got:      $g"
        }
      }
    }
  }
}

function Read-Text([string]$path) {
  [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($path))
}

$shells = switch ($Shell) {
  'both' { @('powershell', 'pwsh') | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue } }
  default { @($Shell) }
}
if (-not $shells) {
  Write-Output 'FAIL no PowerShell to start the launcher with: neither powershell nor pwsh is on the PATH'
  Write-Output 'LAUNCHER-CHECK-FAILED'
  exit 1
}

$saved = @{ Lisp = $env:CL_STRUCTURAL_DIFF_LISP; Program = $env:CL_STRUCTURAL_DIFF_LISP_PROGRAM }
$work = Join-Path ([System.IO.Path]::GetTempPath()) ('launcher-check.' + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
  $env:CL_STRUCTURAL_DIFF_LISP = $Lisp
  $env:CL_STRUCTURAL_DIFF_LISP_PROGRAM = $Program
  Write-Output "Checking $launcher with $Lisp ($Program)"

  # The expected output of the two diffs is the one file of fixtures: the
  # plain diff, then the diff of the rename.
  $expected_diffs = Read-Text (Fixture 'git-expected.txt')
  $header = "similarity index 60%`nrename from shapes.lisp`nrename to new shapes.lisp`nindex 1111111..2222222 100644"

  foreach ($shell in $shells) {
    $old = Fixture 'git-old.lisp'
    $new = Fixture 'git-new.lisp'
    $one = Run-Launcher $shell @('tests/fixtures/git-old.lisp', 'tests/fixtures/git-new.lisp')
    $two = Run-Launcher $shell @('shapes.lisp', $old, '1111111', '100644', $new, '2222222', '100644',
                                 'new shapes.lisp', $header)
    Report "${shell}: the diff of two files, and the diff of a rename with git's words" `
           $expected_diffs ($one.Text + $two.Text) (($one.Status -eq 0) -and ($two.Status -eq 0)) `
           "statuses $($one.Status) and $($two.Status), where 0 and 0 were expected"

    $merged = Join-Path $work "merged-$shell.lisp"
    Copy-Item -LiteralPath (Fixture 'merge-ours.lisp') -Destination $merged
    $merge = Run-Launcher $shell @('--merge', (Fixture 'merge-base.lisp'), $merged,
                                   (Fixture 'merge-theirs.lisp'), '7', 'merged.lisp')
    Report "${shell}: the merge driver writes the merge with its one conflict, with status 1" `
           (Read-Text (Fixture 'merge-expected.lisp')) (Read-Text $merged) ($merge.Status -eq 1) `
           "status $($merge.Status), where 1 was expected"
  }
} finally {
  $env:CL_STRUCTURAL_DIFF_LISP = $saved.Lisp
  $env:CL_STRUCTURAL_DIFF_LISP_PROGRAM = $saved.Program
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed -eq 0) {
  Write-Output 'LAUNCHER-CHECK-PASSED'
  exit 0
} else {
  Write-Output "$($script:failed) checks failed."
  Write-Output 'LAUNCHER-CHECK-FAILED'
  exit 1
}

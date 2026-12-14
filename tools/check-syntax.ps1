# Cheap delimiter balance checker for Dart sources. It ignores parentheses and
# braces inside strings and comments, so a positive result means "braces and
# brackets balance"; it is not a parser and cannot replace `dart analyze`.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$problems = New-Object System.Collections.Generic.List[string]
$files = @()
foreach ($dir in @('lib', 'test', 'integration_test', 'tools')) {
  if (Test-Path -LiteralPath $dir) {
    $files += Get-ChildItem -LiteralPath $dir -Recurse -Filter *.dart -File
  }
}

foreach ($file in $files) {
  $text = Get-Content -Raw -LiteralPath $file.FullName
  $stack = New-Object System.Collections.Generic.Stack[char]
  $line = 1
  $i = 0
  $mode = 'code'          # code | line | block | string
  $quote = [char]0
  $raw = $false
  $blockDepth = 0
  # Stack of active string interpolations: each entry remembers the enclosing
  # quote so the scanner can return to string mode after the matching brace.
  $interp = New-Object System.Collections.Generic.Stack[hashtable]
  $len = $text.Length
  while ($i -lt $len) {
    $c = $text[$i]
    $next = if ($i + 1 -lt $len) { $text[$i + 1] } else { [char]0 }
    if ($c -eq "`n") { $line++ }

    if ($mode -eq 'line') {
      if ($c -eq "`n") { $mode = 'code' }
      $i++; continue
    }
    if ($mode -eq 'block') {
      if ($c -eq '/' -and $next -eq '*') { $blockDepth++; $i += 2; continue }
      if ($c -eq '*' -and $next -eq '/') {
        $blockDepth--
        $i += 2
        if ($blockDepth -le 0) { $mode = 'code' }
        continue
      }
      $i++; continue
    }
    if ($mode -eq 'string') {
      if (-not $raw -and $c -eq '\') { $i += 2; continue }
      if ($c -eq '$' -and $next -eq '{') {
        $interp.Push(@{ quote = $quote; raw = $raw; depth = 0 })
        $mode = 'code'
        $i += 2
        continue
      }
      if ($c -eq $quote) { $mode = 'code'; $i++; continue }
      $i++; continue
    }

    # code mode
    if ($c -eq '/' -and $next -eq '/') { $mode = 'line'; $i += 2; continue }
    if ($c -eq '/' -and $next -eq '*') { $mode = 'block'; $blockDepth = 1; $i += 2; continue }
    if ($c -eq "'" -or $c -eq '"') {
      $raw = ($i -gt 0 -and ($text[$i - 1] -eq 'r'))
      $quote = $c
      $mode = 'string'
      $i++; continue
    }
    if ($c -eq '(' -or $c -eq '{' -or $c -eq '[') {
      if ($c -eq '{' -and $interp.Count -gt 0) { $interp.Peek().depth++ }
      $stack.Push($c)
      $i++
      continue
    }
    if ($c -eq ')' -or $c -eq '}' -or $c -eq ']') {
      if ($c -eq '}' -and $interp.Count -gt 0) {
        if ($interp.Peek().depth -eq 0) {
          $closing = $interp.Pop()
          $quote = $closing.quote
          $raw = $closing.raw
          $mode = 'string'
          $i++
          continue
        }
        $interp.Peek().depth--
      }
      $expected = switch ($c) { ')' { '(' } '}' { '{' } ']' { '[' } }
      if ($stack.Count -eq 0) {
        $relative = Resolve-Path -LiteralPath $file.FullName -Relative
        $problems.Add("${relative}:$line unexpected '$c'")
      } else {
        $open = $stack.Pop()
        if ($open -ne $expected) {
          $relative = Resolve-Path -LiteralPath $file.FullName -Relative
          $problems.Add("${relative}:$line '$c' closes '$open'")
        }
      }
      $i++; continue
    }
    $i++
  }
  if ($stack.Count -gt 0) {
    $relative = Resolve-Path -LiteralPath $file.FullName -Relative
    $problems.Add("$relative has $($stack.Count) unclosed delimiter(s) at end of file")
  }
}

Write-Output "files scanned: $($files.Count)"
if ($problems.Count -eq 0) {
  Write-Output 'Delimiters balance in every scanned file.'
  exit 0
}
Write-Output 'Possible syntax problems:'
foreach ($problem in $problems) { Write-Output "  $problem" }
exit 1

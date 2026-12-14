<#
.SYNOPSIS
  Checks that the source tree is portable and internally consistent.

.DESCRIPTION
  Fails when it finds machine-specific or generated content:

    * drive-letter paths (a letter, a colon, then a slash or backslash)
    * personal home-directory paths copied into source, docs or scripts
    * generated/cache folders committed to the tree
    * translation keys used in code but missing from EN or BN

  Safe to run on any PC; it only reads files.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

$problems = New-Object System.Collections.Generic.List[string]

$scanExtensions = @('*.dart', '*.ps1', '*.md', '*.yaml', '*.yml', '*.json', '*.gradle', '*.kts', '*.xml', '*.plist')
$scanPaths = @('lib', 'test', 'integration_test', 'scripts', 'docs', 'pubspec.yaml', 'analysis_options.yaml', 'README.md', 'DESTINATION_PC_SETUP.md')

$files = @()
foreach ($path in $scanPaths) {
  if (-not (Test-Path -LiteralPath $path)) { continue }
  $item = Get-Item -LiteralPath $path
  if ($item.PSIsContainer) {
    foreach ($pattern in $scanExtensions) {
      $files += Get-ChildItem -LiteralPath $path -Recurse -Filter $pattern -File -ErrorAction SilentlyContinue
    }
  } else {
    $files += $item
  }
}
$files = $files | Sort-Object -Property FullName -Unique

# Built from fragments so this script does not flag its own patterns.
$drivePattern = '[A-Za-z]' + ':[\\/](?![/])'
$userPattern = '(Us' + 'ers[\\/](?!<)|/ho' + 'me/(?!<)|Docu' + 'ments[\\/]ARVION)'

foreach ($file in $files) {
  $relative = Resolve-Path -LiteralPath $file.FullName -Relative
  $lineNumber = 0
  foreach ($line in Get-Content -LiteralPath $file.FullName) {
    $lineNumber++
    if ($line -match $drivePattern) {
      $problems.Add("absolute drive path: ${relative}:$lineNumber")
    }
    if ($line -match $userPattern) {
      $problems.Add("personal path: ${relative}:$lineNumber")
    }
  }
}

foreach ($forbidden in @('.dart_tool', 'build', '.gradle', 'windows/flutter/ephemeral', '.idea')) {
  if (Test-Path -LiteralPath $forbidden) {
    $problems.Add("generated folder present (must stay untracked): $forbidden")
  }
}

# Translation parity (used keys vs EN/BN tables).
if (Test-Path -LiteralPath 'tools/check-keys.ps1') {
  Write-Host 'Checking translation keys ...' -ForegroundColor Cyan
  $keyOutput = & powershell -NoProfile -ExecutionPolicy Bypass -File 'tools/check-keys.ps1'
  $inMissingSection = $false
  foreach ($line in $keyOutput) {
    if ($line -match '^--- (missing in|in en but not)') { $inMissingSection = $true; continue }
    if ($line -match '^--- ') { $inMissingSection = $false; continue }
    if ($inMissingSection -and $line.Trim().Length -gt 0 -and $line -notmatch '\$\{') {
      $problems.Add("translation key missing: $line")
    }
  }
}

Write-Host ''
if ($problems.Count -eq 0) {
  Write-Host 'Source verification passed: no machine-specific paths, no generated folders, translations in parity.' -ForegroundColor Green
  exit 0
}
Write-Host 'Source verification found problems:' -ForegroundColor Red
foreach ($problem in $problems) { Write-Host "  - $problem" -ForegroundColor Yellow }
exit 1

# Lists translation keys used in lib/ but missing from the EN or BN tables.
# Development helper only; not part of the shipped application.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$used = New-Object System.Collections.Generic.HashSet[string]
$files = Get-ChildItem -Path 'lib' -Recurse -Filter *.dart
foreach ($file in $files) {
  $text = Get-Content -Raw -LiteralPath $file.FullName
  foreach ($match in [regex]::Matches($text, "\.t\(\s*'([^']+)'")) {
    [void]$used.Add($match.Groups[1].Value)
  }
  foreach ($match in [regex]::Matches($text, "tr\(\s*'([^']+)'")) {
    [void]$used.Add($match.Groups[1].Value)
  }
}

function Read-Keys([string]$path) {
  $text = Get-Content -Raw -LiteralPath $path
  $set = New-Object System.Collections.Generic.HashSet[string]
  foreach ($match in [regex]::Matches($text, "'([^']+)':")) {
    [void]$set.Add($match.Groups[1].Value)
  }
  return $set
}

$en = Read-Keys 'lib/core/localization/translations_en.dart'
$bn = Read-Keys 'lib/core/localization/translations_bn.dart'

$dynamicPrefixes = @('status.', 'reports.', 'common.')
$missingEn = New-Object System.Collections.Generic.List[string]
$missingBn = New-Object System.Collections.Generic.List[string]
foreach ($key in ($used | Sort-Object)) {
  $isDynamic = $false
  foreach ($prefix in $dynamicPrefixes) {
    if ($key -eq $prefix) { $isDynamic = $true }
  }
  if ($isDynamic) { continue }
  if (-not $en.Contains($key)) { $missingEn.Add($key) }
  if (-not $bn.Contains($key)) { $missingBn.Add($key) }
}

Write-Output "used keys: $($used.Count)"
Write-Output "en keys: $($en.Count)  bn keys: $($bn.Count)"
Write-Output "--- missing in en ---"
$missingEn | ForEach-Object { Write-Output $_ }
Write-Output "--- missing in bn ---"
$missingBn | ForEach-Object { Write-Output $_ }
Write-Output "--- in en but not bn ---"
($en | Where-Object { -not $bn.Contains($_) } | Sort-Object) | ForEach-Object { Write-Output $_ }

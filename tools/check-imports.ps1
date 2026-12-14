# Verifies that every relative import in lib/ and test/ resolves to a real file.
# Development helper; cannot replace the Dart analyzer.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$missing = New-Object System.Collections.Generic.List[string]
$checked = 0
$files = @()
foreach ($dir in @('lib', 'test', 'integration_test')) {
  if (Test-Path -LiteralPath $dir) {
    $files += Get-ChildItem -LiteralPath $dir -Recurse -Filter *.dart -File
  }
}

foreach ($file in $files) {
  $text = Get-Content -Raw -LiteralPath $file.FullName
  foreach ($match in [regex]::Matches($text, "import\s+'([^']+)';")) {
    $target = $match.Groups[1].Value
    if ($target -like 'package:*' -or $target -like 'dart:*') { continue }
    $checked++
    $resolved = [System.IO.Path]::GetFullPath((Join-Path $file.DirectoryName $target))
    if (-not (Test-Path -LiteralPath $resolved)) {
      $relative = Resolve-Path -LiteralPath $file.FullName -Relative
      $missing.Add("$relative -> $target")
    }
  }
}

Write-Output "relative imports checked: $checked"
if ($missing.Count -eq 0) {
  Write-Output 'All relative imports resolve.'
  exit 0
}
Write-Output 'Unresolved imports:'
foreach ($item in $missing) { Write-Output "  $item" }
exit 1

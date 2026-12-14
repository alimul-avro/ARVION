<#
.SYNOPSIS
  Runs the Dart static analyzer and code formatting check.

.DESCRIPTION
  Fails with the analyzer's exit code so a broken build cannot be mistaken for
  a clean one. `dart format --output=none --set-exit-if-changed` reports files
  that would be reformatted without touching them.
#>
[CmdletBinding()]
param([switch]$Fix)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter was not found on PATH.'
  exit 1
}

Write-Host 'flutter pub get (ensures .dart_tool exists) ...' -ForegroundColor DarkGray
flutter pub get | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host 'Dependency resolution failed.' -ForegroundColor Red
  exit $LASTEXITCODE
}

if ($Fix) {
  Write-Host 'dart format lib test integration_test ...' -ForegroundColor Cyan
  dart format lib test integration_test
} else {
  Write-Host 'dart format --set-exit-if-changed ...' -ForegroundColor Cyan
  dart format --output=none --set-exit-if-changed lib test integration_test
  $formatCode = $LASTEXITCODE
}

Write-Host 'flutter analyze ...' -ForegroundColor Cyan
flutter analyze
$analyzeCode = $LASTEXITCODE

if ($analyzeCode -ne 0) {
  Write-Host "flutter analyze failed with exit code $analyzeCode" -ForegroundColor Red
  exit $analyzeCode
}
if (-not $Fix -and $formatCode -ne 0) {
  Write-Host 'Some files are not formatted. Run .\scripts\Analyze-Project.ps1 -Fix' -ForegroundColor Yellow
  exit $formatCode
}
Write-Host 'Static analysis passed.' -ForegroundColor Green
exit 0

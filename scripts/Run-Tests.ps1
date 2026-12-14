<#
.SYNOPSIS
  Runs the automated test suites.

.PARAMETER Integration
  Also runs integration_test/ (needs a device or the Windows desktop target).

.PARAMETER File
  Run a single test file, e.g. test/unit/money_test.dart.

.NOTES
  The database and PDF tests need a working sqlite3 library and the bundled
  fonts. If sqlite3 is missing, database tests report themselves as skipped
  instead of failing; read docs/TESTING.md before treating a skip as a pass.
#>
[CmdletBinding()]
param(
  [switch]$Integration,
  [string]$File,
  [switch]$Coverage
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter was not found on PATH.'
  exit 1
}

flutter pub get | Out-Null
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$target = if ($File) { $File } else { 'test' }
$arguments = @('test', $target)
if ($Coverage) { $arguments += '--coverage' }

Write-Host ("flutter {0}" -f ($arguments -join ' ')) -ForegroundColor Cyan
flutter @arguments
$testCode = $LASTEXITCODE
if ($testCode -ne 0) {
  Write-Host "Tests failed with exit code $testCode" -ForegroundColor Red
  exit $testCode
}

if ($Integration) {
  Write-Host 'flutter test integration_test ...' -ForegroundColor Cyan
  flutter test integration_test
  if ($LASTEXITCODE -ne 0) {
    Write-Host "Integration tests failed with exit code $LASTEXITCODE" -ForegroundColor Red
    exit $LASTEXITCODE
  }
}

Write-Host 'All executed tests passed.' -ForegroundColor Green
exit 0

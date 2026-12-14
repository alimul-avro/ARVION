<#
.SYNOPSIS
  Resolves the Dart/Flutter dependencies and writes pubspec.lock.

.DESCRIPTION
  Run this on a machine that has Flutter. The lockfile it produces must be
  committed so every PC resolves identical package versions.
#>
[CmdletBinding()]
param([switch]$Clean)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter was not found on PATH. Run Check-Environment.ps1 first.'
  exit 1
}

if ($Clean -and (Test-Path -LiteralPath (Join-Path $root '.dart_tool'))) {
  Write-Host 'Removing .dart_tool ...' -ForegroundColor Yellow
  Remove-Item -LiteralPath (Join-Path $root '.dart_tool') -Recurse -Force
}

Write-Host 'Running flutter pub get ...' -ForegroundColor Cyan
flutter pub get
$code = $LASTEXITCODE
if ($code -ne 0) {
  Write-Host "flutter pub get failed with exit code $code" -ForegroundColor Red
  exit $code
}

if (Test-Path -LiteralPath (Join-Path $root 'pubspec.lock')) {
  Write-Host 'pubspec.lock is present - commit it.' -ForegroundColor Green
} else {
  Write-Host 'pubspec.lock was not created.' -ForegroundColor Yellow
}
Write-Host 'No code generation step is required: the database SQL is hand written and there are no ARB files.' -ForegroundColor DarkGray
exit 0

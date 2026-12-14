<#
.SYNOPSIS
  Prepares the checkout on a fresh machine.

.DESCRIPTION
  1. Verifies Flutter is present.
  2. Generates the windows/ and android/ platform folders with the *installed*
     Flutter version when they are missing (never overwrites existing ones).
  3. Resolves dependencies.

  Everything runs inside this folder; no absolute paths are written anywhere.
#>
[CmdletBinding()]
param([switch]$Force)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter was not found on PATH. Install Flutter and reopen the terminal.'
  exit 1
}

Write-Host "Project root: $root" -ForegroundColor Cyan

# Platform folders are generated from the app's own package name; passing the
# existing directory is how `flutter create` adds missing platforms.
$needsPlatforms = (-not (Test-Path -LiteralPath (Join-Path $root 'windows'))) -or
                  (-not (Test-Path -LiteralPath (Join-Path $root 'android')))
if ($needsPlatforms -or $Force) {
  Write-Host 'Generating Windows/Android platform folders ...' -ForegroundColor Cyan
  flutter create --platforms=windows,android --project-name arvion --org com.arvion .
  if ($LASTEXITCODE -ne 0) {
    Write-Host "flutter create failed with exit code $LASTEXITCODE" -ForegroundColor Red
    exit $LASTEXITCODE
  }
  Write-Host 'Platform folders are ready. Review windows/ and android/ into source control.' -ForegroundColor Green
} else {
  Write-Host 'Platform folders already exist - leaving them untouched.' -ForegroundColor Green
}

Write-Host 'Resolving dependencies ...' -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) {
  Write-Host "flutter pub get failed with exit code $LASTEXITCODE" -ForegroundColor Red
  exit $LASTEXITCODE
}

Write-Host ''
Write-Host 'Setup complete. Next: .\scripts\Analyze-Project.ps1' -ForegroundColor Green
exit 0

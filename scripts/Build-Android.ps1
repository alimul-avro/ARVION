<#
.SYNOPSIS
  Builds an Android APK.

.DESCRIPTION
  Needs the Android SDK, a JDK and `flutter doctor --android-licenses` accepted.
  Release builds are unsigned unless android/key.properties is configured; see
  docs/BUILD_GUIDE.md. Never commit keystores or passwords.

.PARAMETER Split
  Build per-ABI APKs instead of one universal APK.
#>
[CmdletBinding()]
param([switch]$DebugBuild, [switch]$Split, [switch]$AppBundle)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter was not found on PATH.'
  exit 1
}
if (-not (Test-Path -LiteralPath 'android')) {
  Write-Error 'The android\ folder is missing. Run .\scripts\Setup-Project.ps1 first.'
  exit 1
}

Write-Host 'flutter doctor (Android section) ...' -ForegroundColor DarkGray
flutter doctor | Out-Host

$arguments = @('build')
if ($AppBundle) { $arguments += 'appbundle' } else { $arguments += 'apk' }
$arguments += if ($DebugBuild) { '--debug' } else { '--release' }
if ($Split) { $arguments += '--split-per-abi' }

Write-Host ("flutter {0}" -f ($arguments -join ' ')) -ForegroundColor Cyan
flutter @arguments
if ($LASTEXITCODE -ne 0) {
  Write-Host "Android build failed with exit code $LASTEXITCODE" -ForegroundColor Red
  Write-Host 'Common causes: ANDROID_HOME not set, licences not accepted, missing JDK.' -ForegroundColor Yellow
  exit $LASTEXITCODE
}

$outputs = Get-ChildItem -Path 'build\app\outputs' -Recurse -Include *.apk, *.aab -File -ErrorAction SilentlyContinue
foreach ($output in $outputs) {
  Write-Host ("Built: {0} ({1:N1} MB)" -f $output.FullName, ($output.Length / 1MB)) -ForegroundColor Green
}
exit 0

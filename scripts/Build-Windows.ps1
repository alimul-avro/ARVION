<#
.SYNOPSIS
  Builds the Windows release.

.NOTES
  Requires Visual Studio 2022 with the "Desktop development with C++" workload.
  The output lands in build\windows\x64\runner\Release (never commit build/).
#>
[CmdletBinding()]
param([switch]$DebugBuild)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Error 'Flutter was not found on PATH.'
  exit 1
}
if (-not (Test-Path -LiteralPath 'windows')) {
  Write-Error 'The windows\ folder is missing. Run .\scripts\Setup-Project.ps1 first.'
  exit 1
}

$mode = if ($DebugBuild) { '--debug' } else { '--release' }
Write-Host "flutter build windows $mode ..." -ForegroundColor Cyan
flutter build windows $mode
if ($LASTEXITCODE -ne 0) {
  Write-Host "Windows build failed with exit code $LASTEXITCODE" -ForegroundColor Red
  exit $LASTEXITCODE
}

$configDir = if ($DebugBuild) { 'Debug' } else { 'Release' }
$exe = Get-ChildItem -Path 'build\windows' -Recurse -Filter 'arvion.exe' -File -ErrorAction SilentlyContinue |
       Where-Object { $_.DirectoryName -match "\\$configDir$" } |
       Select-Object -First 1
if ($exe) {
  Write-Host "Built: $($exe.FullName)" -ForegroundColor Green
  Write-Host 'Copy the whole Release folder (exe + data + DLLs), not just the exe.' -ForegroundColor DarkGray
} else {
  Write-Host 'Build finished but arvion.exe was not found - check the flutter output above.' -ForegroundColor Yellow
}
exit 0

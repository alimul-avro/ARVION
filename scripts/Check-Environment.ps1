<#
.SYNOPSIS
  Reports whether this PC has everything ARVION needs.

.DESCRIPTION
  Read-only. Prints the resolved project root and the version of each required
  tool. Windows desktop builds need Visual Studio C++ tools; Android builds need
  the Android SDK and a JDK. Exit code 0 when Flutter is usable, 1 otherwise.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

Write-Host "ARVION project root: $root" -ForegroundColor Cyan
Write-Host ("PowerShell {0}" -f $PSVersionTable.PSVersion) -ForegroundColor DarkGray
Write-Host ''

function Show-Tool {
  param([string]$Name, [string]$Command, [string[]]$Arguments = @('--version'))

  $tool = Get-Command $Command -ErrorAction SilentlyContinue
  if ($null -eq $tool) {
    Write-Host ("[missing] {0}" -f $Name) -ForegroundColor Red
    return $false
  }
  Write-Host ("[ok]      {0} -> {1}" -f $Name, $tool.Source) -ForegroundColor Green
  try {
    $output = & $Command @Arguments 2>&1 | Select-Object -First 3
    foreach ($line in $output) { Write-Host "          $line" -ForegroundColor DarkGray }
  } catch {
    Write-Host "          (version check failed: $($_.Exception.Message))" -ForegroundColor Yellow
  }
  return $true
}

$flutterOk = Show-Tool -Name 'Flutter' -Command 'flutter' -Arguments @('--version')
Write-Host ''
$dartOk = Show-Tool -Name 'Dart' -Command 'dart'
Write-Host ''
$javaOk = Show-Tool -Name 'Java' -Command 'java' -Arguments @('-version')
Write-Host ''
$gitOk = Show-Tool -Name 'Git' -Command 'git' -Arguments @('--version')

Write-Host ''
Write-Host 'Android SDK' -ForegroundColor Cyan
if ($env:ANDROID_HOME) { Write-Host "  ANDROID_HOME = $($env:ANDROID_HOME)" }
if ($env:ANDROID_SDK_ROOT) { Write-Host "  ANDROID_SDK_ROOT = $($env:ANDROID_SDK_ROOT)" }
if (-not $env:ANDROID_HOME -and -not $env:ANDROID_SDK_ROOT) {
  Write-Host '  not configured (Android builds will fail)' -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Windows desktop toolchain' -ForegroundColor Cyan
$vsWhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (Test-Path -LiteralPath $vsWhere) {
  $vs = & $vsWhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property displayName
  if ($vs) { Write-Host "  $vs" -ForegroundColor Green } else { Write-Host '  Visual Studio C++ workload not found' -ForegroundColor Yellow }
} else {
  Write-Host '  vswhere.exe not found - install Visual Studio 2022 with "Desktop development with C++"' -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Project files' -ForegroundColor Cyan
foreach ($file in @('pubspec.yaml', 'analysis_options.yaml', 'lib\main.dart')) {
  $path = Join-Path $root $file
  if (Test-Path -LiteralPath $path) {
    Write-Host "  [ok]      $file" -ForegroundColor Green
  } else {
    Write-Host "  [missing] $file" -ForegroundColor Red
  }
}
if (Test-Path -LiteralPath (Join-Path $root 'pubspec.lock')) {
  Write-Host '  [ok]      pubspec.lock' -ForegroundColor Green
} else {
  Write-Host '  [pending] pubspec.lock - run Get-Dependencies.ps1 on the machine with Flutter' -ForegroundColor Yellow
}
foreach ($dir in @('android', 'windows')) {
  if (Test-Path -LiteralPath (Join-Path $root $dir)) {
    Write-Host "  [ok]      $dir\" -ForegroundColor Green
  } else {
    Write-Host "  [pending] $dir\ - created by Setup-Project.ps1" -ForegroundColor Yellow
  }
}

Write-Host ''
if (-not $flutterOk) {
  Write-Host 'Flutter is not on PATH. Install it, reopen the terminal, then run this script again.' -ForegroundColor Red
  exit 1
}
Write-Host 'Environment looks usable for Flutter development.' -ForegroundColor Green
if (-not $javaOk) { Write-Host 'Note: a JDK is still required for Android builds.' -ForegroundColor Yellow }
if (-not $gitOk) { Write-Host 'Note: Git is optional (source control only).' -ForegroundColor DarkGray }
exit 0

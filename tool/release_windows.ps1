<#
.SYNOPSIS
  Baut MusicHub für Windows: Release-Build, ZIP zum Entpacken und (falls Inno
  Setup installiert ist) den Installer. Ergebnis landet in dist\.
  Die Update-Prüfung fragt standardmäßig die GitHub-Releases ab
  (lib/app/app_info.dart); die latest.json legt die Release-Pipeline an.

.EXAMPLE
  .\tool\release_windows.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Version aus pubspec.yaml (ohne +Build).
$line = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)' | Select-Object -First 1
if (-not $line) { throw 'Keine Version in pubspec.yaml gefunden' }
$version = ($line.Matches[0].Groups[1].Value -split '\+')[0]
Write-Host "MusicHub $version"

flutter build windows --release "--dart-define=MUSICHUB_VERSION=$version"
if ($LASTEXITCODE -ne 0) { throw 'flutter build windows fehlgeschlagen' }

$release = Join-Path $root 'build\windows\x64\runner\Release'

# Visual-C++-Laufzeit mitliefern: fehlt sie auf einem frischen Windows,
# startet die App sonst nicht. Die DLLs dürfen weitergegeben werden.
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
  $src = Join-Path $env:WINDIR "System32\$dll"
  if (Test-Path $src) { Copy-Item $src $release -Force }
  else { Write-Warning "$dll nicht gefunden, wird nicht mitgeliefert" }
}

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null

$zip = Join-Path $dist "MusicHub-$version-Windows.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path (Join-Path $release '*') -DestinationPath $zip
Write-Host "ZIP: $zip"

$iscc = @(
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($iscc) {
  & $iscc "/DAppVersion=$version" "/DSourceDir=$release" "/DOutputDir=$dist" (Join-Path $root 'installer\windows\musichub.iss')
  if ($LASTEXITCODE -ne 0) { throw 'Inno Setup fehlgeschlagen' }
} else {
  Write-Warning 'Inno Setup 6 nicht gefunden: nur ZIP erstellt (https://jrsoftware.org/isdl.php).'
}

Write-Host "Fertig. Dateien in $dist"

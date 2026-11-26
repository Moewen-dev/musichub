<#
.SYNOPSIS
  Baut MusicHub für Windows: Release-Build, ZIP zum Entpacken und (falls Inno
  Setup installiert ist) den Installer. Ergebnis landet in dist\.

.PARAMETER UpdateUrl
  Adresse der latest.json auf dem vServer, z. B.
  https://example.org/musichub/latest.json. Ohne Angabe: keine Update-Prüfung.

.PARAMETER DownloadUrl
  Link, den latest.json als Download-Seite nennt (passwortgeschützter Bereich).

.EXAMPLE
  .\tool\release_windows.ps1 -UpdateUrl https://example.org/musichub/latest.json -DownloadUrl https://example.org/musichub/
#>
param(
  [string]$UpdateUrl = '',
  [string]$DownloadUrl = '',
  [string]$Notes = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Version aus pubspec.yaml (ohne +Build).
$line = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)' | Select-Object -First 1
if (-not $line) { throw 'Keine Version in pubspec.yaml gefunden' }
$version = ($line.Matches[0].Groups[1].Value -split '\+')[0]
Write-Host "MusicHub $version"

$defines = @("--dart-define=MUSICHUB_VERSION=$version")
if ($UpdateUrl) { $defines += "--dart-define=MUSICHUB_UPDATE_URL=$UpdateUrl" }

flutter build windows --release @defines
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

# latest.json zum Hochladen auf den vServer.
$latest = [ordered]@{ version = $version; url = $(if ($DownloadUrl) { $DownloadUrl } else { 'https://…/musichub/' }) }
if ($Notes) { $latest.notes = $Notes }
$latest | ConvertTo-Json | Out-File -Encoding utf8 (Join-Path $dist 'latest.json')
Write-Host "Fertig. Dateien in $dist"

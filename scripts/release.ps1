#requires -Version 5.1
<#
Builds, signs, verifies, hashes and (with -Publish) releases the Android APK.

  scripts\release.ps1              build + sign + verify + hash + back up
  scripts\release.ps1 -Publish     ... and create/upload the GitHub release

Signing uses android/key.properties (git-ignored). Every published APK must be
signed with the same key, or Android refuses to install it as an update.
The Wi-Fi credentials come from wifi.local.json (git-ignored) and are compiled
into the APK with --dart-define, so the source tree never contains them.
#>
param(
    [switch]$Publish,
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$repo = '01annanogero-coder/annan-wifi-app'
$appName = 'AnnanWiFi'

$pubspec = Get-Content 'pubspec.yaml' -Raw
$versionMatch = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)')
if (-not $versionMatch.Success) { throw 'Could not read version from pubspec.yaml' }
$version = $versionMatch.Groups[1].Value

$ssid = 'ANNAN-WiFi'
$password = ''
$portal = 'http://192.168.137.1:8080'
if (Test-Path 'wifi.local.json') {
    $local = Get-Content 'wifi.local.json' -Raw | ConvertFrom-Json
    if ($local.ssid) { $ssid = $local.ssid }
    if ($local.password) { $password = $local.password }
    if ($local.portal) { $portal = $local.portal }
}
if (-not $password) {
    Write-Warning 'No Wi-Fi password in wifi.local.json; one-tap join keeps no credentials until the portal sends them.'
}

Write-Host "== $appName $version"

$built = 'build\app\outputs\flutter-apk\app-release.apk'

if (-not $SkipBuild) {
    if (-not (Test-Path 'android/key.properties')) {
        throw 'Missing android/key.properties. Copy the key backup before publishing.'
    }
    # Flutter writes JVM warnings to stderr; PowerShell 5.1 turns those into
    # terminating errors when $ErrorActionPreference is Stop. Let them through.
    # Remove the previous artifact first: if the build fails, the script must
    # not quietly package (and publish) the old APK.
    Remove-Item $built -Force -ErrorAction SilentlyContinue
    $ErrorActionPreference = 'Continue'
    flutter build apk --release `
        --dart-define="WIFI_SSID=$ssid" `
        --dart-define="WIFI_PASSWORD=$password" `
        --dart-define="PORTAL_URL=$portal" `
        --dart-define="APP_VERSION=$version" 2>&1 | Out-Host
    $ErrorActionPreference = 'Stop'
}

if (-not (Test-Path $built)) { throw "Build did not produce $built" }

New-Item -ItemType Directory -Force dist | Out-Null
$out = "dist\$appName-$version.apk"
Copy-Item $built $out -Force

# Signature check: an APK signed by another key cannot update an installed copy.
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$apksigner = Get-ChildItem (Join-Path $sdk 'build-tools\*\apksigner.bat') -ErrorAction SilentlyContinue |
    Sort-Object FullName | Select-Object -Last 1

if ($apksigner) {
    # apksigner is a Java launcher; Flutter finds the JDK itself, this script
    # has to point at the Android Studio runtime explicitly.
    if (-not $env:JAVA_HOME -or -not (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
        foreach ($candidate in @(
            (Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'),
            (Join-Path $env:LOCALAPPDATA 'Programs\Android Studio\jbr')
        )) {
            if (Test-Path (Join-Path $candidate 'bin\java.exe')) {
                $env:JAVA_HOME = $candidate
                $env:PATH = "$candidate\bin;$env:PATH"
                break
            }
        }
    }
    if (-not $env:JAVA_HOME) { throw 'JAVA_HOME is not set and no Android Studio JDK was found.' }

    $ErrorActionPreference = 'Continue'
    $verify = & $apksigner.FullName verify --print-certs $out 2>&1 | Out-String
    $signExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($signExit -ne 0) { throw "Signature verification failed:`n$verify" }
    ($verify -split "`n" | Where-Object { $_ -match 'certificate DN|Verified using' } |
        Select-Object -First 3) | ForEach-Object { Write-Host "   $($_.Trim())" }
}

$hash = (Get-FileHash $out -Algorithm SHA256).Hash.ToLower()
$sizeMb = (Get-Item $out).Length / 1MB
Write-Host ("== {0}  {1:N1} MB  sha256 {2}" -f $out, $sizeMb, $hash)

# Keep a copy beside the keystore backup, one folder above this repository.
$backup = Join-Path (Split-Path -Parent $root) 'keys\releases'
New-Item -ItemType Directory -Force $backup | Out-Null
Copy-Item $out $backup -Force
"$hash  $appName-$version.apk" | Set-Content (Join-Path $backup 'SHA256SUMS.txt') -Encoding ascii

if ($Publish) {
    New-Item -ItemType Directory -Force dist | Out-Null
    $notesFile = "dist\release-notes-$version.md"
    @"
One-tap Wi-Fi, live usage, alerts and QR sharing for Annan Wi-Fi.

- Live time and data left, read from the hotspot every few seconds
- Background alerts: joined, 80% / 95% data, 10 / 2 minutes left, pass ended
- Wi-Fi QR code with the password, for easy sharing
- Self-updates from this repository

sha256: $hash
"@ | Set-Content $notesFile -Encoding utf8

    $ErrorActionPreference = 'Continue'
    gh release view "v$version" --repo $repo *> $null
    $exists = ($LASTEXITCODE -eq 0)
    if ($exists) {
        gh release upload "v$version" $out --repo $repo --clobber
    } else {
        gh release create "v$version" $out --repo $repo --title "Annan Wi-Fi $version" --notes-file $notesFile
    }
    $releaseExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($releaseExit -ne 0) { throw 'GitHub release failed' }
    Write-Host "== published v$version"
}

Write-Host "Done: $out"

<#
.SYNOPSIS
  Signs every unsigned .aab in a folder with the Omega UI upload key and verifies each one.
  Works on any batch: drop the bundles in one folder and run this from (or point it at) that folder.

  Requires env vars (never commit secrets):
    OMEGA_KEYSTORE_PATH, OMEGA_KEYSTORE_PASS, OMEGA_KEY_ALIAS, OMEGA_KEY_PASS (optional; defaults to keystore pass)
.EXAMPLE
  $env:OMEGA_KEYSTORE_PATH = 'C:\path\to\omegaui-upload.jks'
  $env:OMEGA_KEYSTORE_PASS = '<keystore password>'
  $env:OMEGA_KEY_ALIAS     = 'omegaui-upload'
  .\sign-all.ps1                      # signs the .aab files next to this script
  .\sign-all.ps1 -InputDir C:\bundles # or a folder you name
#>
param(
  [string]$InputDir = $PSScriptRoot,
  [string]$OutDir = (Join-Path $InputDir 'signed')
)
$ErrorActionPreference = 'Stop'

$ks = $env:OMEGA_KEYSTORE_PATH
$ksPass = $env:OMEGA_KEYSTORE_PASS
$alias = $env:OMEGA_KEY_ALIAS
$keyPass = if ($env:OMEGA_KEY_PASS) { $env:OMEGA_KEY_PASS } else { $ksPass }

if (-not $ks -or -not (Test-Path $ks) -or -not $ksPass -or -not $alias) {
  Write-Error "Set OMEGA_KEYSTORE_PATH (existing file), OMEGA_KEYSTORE_PASS, and OMEGA_KEY_ALIAS before running."
  exit 1
}

$jbrBin = "C:\Program Files\Android\Android Studio1\jbr\bin"
$jarsigner = if (Test-Path "$jbrBin\jarsigner.exe") { "$jbrBin\jarsigner.exe" } else { "jarsigner" }
$keytool = if (Test-Path "$jbrBin\keytool.exe") { "$jbrBin\keytool.exe" } else { "keytool" }

$bundles = Get-ChildItem -Path $InputDir -Filter '*.aab' -File | Where-Object { $_.Name -notlike '*-signed.aab' }
if (-not $bundles) { Write-Error "No .aab files found in $InputDir"; exit 1 }

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

foreach ($b in $bundles) {
  $name = ($b.BaseName -replace '-unsigned$', '') + '-signed.aab'
  $dst = Join-Path $OutDir $name
  Copy-Item $b.FullName $dst -Force

  & $jarsigner -keystore $ks -storepass $ksPass -keypass $keyPass `
    -sigalg SHA256withRSA -digestalg SHA-256 $dst $alias | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "jarsigner failed for $($b.Name)" }

  # No -strict: it fails every self-signed upload key. An unsigned file also exits 0, so read the answer too.
  $check = (& $jarsigner -verify $dst) -join "`n"
  if ($LASTEXITCODE -ne 0 -or $check -notmatch 'jar verified') { throw "signature verification failed for $($b.Name)" }

  $cert = (& $keytool -printcert -jarfile $dst | Select-String "SHA256:" | Select-Object -First 1).ToString().Trim()
  Write-Host "SIGNED OK | $(Split-Path $dst -Leaf) | size=$((Get-Item $dst).Length) | cert_$cert"
}
Write-Host "Done. Signed bundles are in $OutDir"

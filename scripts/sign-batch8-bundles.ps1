<#
.SYNOPSIS
  Signs all 7 Batch 8 API 36 TWA release AABs locally using Brad's upload keystore (env vars only, never commit secrets).
  Supports signing the staged Dropbox unsigned AABs (default) or local omega-app-builds outputs.
.EXAMPLE
  $env:OMEGA_KEYSTORE_PATH = 'C:\Users\tegdg\keystore\<your-upload-keystore>.jks'
  $env:OMEGA_KEYSTORE_PASS = '<from-1Password>'
  $env:OMEGA_KEY_ALIAS     = '<your-key-alias>'
  # Optional: -DdVariant A (Reader, recommended) or B (Play Billing 1.2.0)
  .\sign-batch8-bundles.ps1 -DdVariant A
#>
param(
  [ValidateSet('A', 'B')]
  [string]$DdVariant = 'A',
  [string]$InputDir = 'C:\Users\tegdg\Dropbox\Muse Bridge\from-antigravity\prompt-123-artifacts\batch8-aabs',
  [string]$DdVariantDir = 'C:\Users\tegdg\Dropbox\Muse Bridge\from-antigravity\prompt-126-artifacts',
  [string]$OutDir = 'C:\Users\tegdg\Projects\prompt-96-work\omega-app-builds\signed-batch8-bundles'
)
$ErrorActionPreference = 'Stop'

$ks = $env:OMEGA_KEYSTORE_PATH
$ksPass = $env:OMEGA_KEYSTORE_PASS
$alias = $env:OMEGA_KEY_ALIAS
$keyPass = if ($env:OMEGA_KEY_PASS) { $env:OMEGA_KEY_PASS } else { $ksPass }

if (-not $ks -or -not (Test-Path $ks) -or -not $ksPass -or -not $alias) {
  Write-Error "Set OMEGA_KEYSTORE_PATH (existing file), OMEGA_KEYSTORE_PASS, and OMEGA_KEY_ALIAS from 1Password before running."
  exit 1
}

$jbrBin = "C:\Program Files\Android\Android Studio1\jbr\bin"
$jarsigner = if (Test-Path "$jbrBin\jarsigner.exe") { "$jbrBin\jarsigner.exe" } else { "jarsigner" }
$keytool = if (Test-Path "$jbrBin\keytool.exe") { "$jbrBin\keytool.exe" } else { "keytool" }

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$ddFile = if ($DdVariant -eq 'A') {
  Join-Path $DdVariantDir 'com.omegaui.deterministicdashboard-vc1-api36-variantA-reader-unsigned.aab'
} else {
  Join-Path $DdVariantDir 'com.omegaui.deterministicdashboard-vc1-api36-variantB-playbilling-unsigned.aab'
}

$targets = @(
  @{ pkg = 'com.omegaui.capturetrackcore'; src = (Join-Path $InputDir 'com.omegaui.capturetrackcore-vc1-api36-unsigned.aab') },
  @{ pkg = 'com.omegaui.cloudspend'; src = (Join-Path $InputDir 'com.omegaui.cloudspend-vc1-api36-unsigned.aab') },
  @{ pkg = 'com.omegaui.deterministicdashboard'; src = $ddFile },
  @{ pkg = 'com.omegaui.omegadeploy'; src = (Join-Path $InputDir 'com.omegaui.omegadeploy-vc1-api36-unsigned.aab') },
  @{ pkg = 'com.omegaui.biztrack'; src = (Join-Path $InputDir 'com.omegaui.biztrack-vc1-api36-unsigned.aab') },
  @{ pkg = 'com.omegaui.contactflowpro'; src = (Join-Path $InputDir 'com.omegaui.contactflowpro-vc1-api36-unsigned.aab') },
  @{ pkg = 'com.omegaui.synergytoolkit'; src = (Join-Path $InputDir 'com.omegaui.synergytoolkit-vc1-api36-unsigned.aab') }
)

foreach ($t in $targets) {
  if (-not (Test-Path $t.src)) { throw "Missing unsigned AAB: $($t.src)" }
  $dst = Join-Path $OutDir "$($t.pkg)-vc1-api36-signed.aab"
  Copy-Item $t.src $dst -Force

  & $jarsigner -keystore $ks -storepass $ksPass -keypass $keyPass `
    -sigalg SHA256withRSA -digestalg SHA-256 $dst $alias | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "jarsigner failed for $($t.pkg)" }

  & $jarsigner -verify -strict $dst | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "signature verification failed for $($t.pkg)" }

  $sha = (Get-FileHash $dst -Algorithm SHA256).Hash
  $cert = (& $keytool -printcert -jarfile $dst | Select-String "SHA256:" | Select-Object -First 1).ToString().Trim()
  Write-Host "SIGNED OK | $($t.pkg) | size=$((Get-Item $dst).Length) | aab_sha256=$sha | upload_cert_$cert"
}

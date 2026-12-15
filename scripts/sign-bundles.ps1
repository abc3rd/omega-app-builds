<#
.SYNOPSIS
  Signs all 5 Prompt 96/98 Workstream B AABs for the 2026-12-16 03:00 EST internal upload window.
  Requires env vars (never commit secrets):
    OMEGA_KEYSTORE_PATH, OMEGA_KEYSTORE_PASS, OMEGA_KEY_ALIAS, OMEGA_KEY_PASS (optional; defaults to keystore pass)
#>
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

$repoRoot = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $repoRoot "signed-bundles"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$flavors = @("mapline", "cloudqr", "glytchos", "qrsync", "specter")
foreach ($f in $flavors) {
  $src = Join-Path $repoRoot "app\build\outputs\bundle\${f}Release\app-${f}-release.aab"
  if (-not (Test-Path $src)) { throw "Missing unsigned bundle: $src" }
  $dst = Join-Path $outDir "app-${f}-release-signed.aab"
  Copy-Item $src $dst -Force

  & $jarsigner -keystore $ks -storepass $ksPass -keypass $keyPass `
    -sigalg SHA256withRSA -digestalg SHA-256 $dst $alias | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "jarsigner failed for $f" }

  & $jarsigner -verify -strict $dst | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "signature verification failed for $f" }

  $sha = (Get-FileHash $dst -Algorithm SHA256).Hash
  $cert = (& $keytool -printcert -jarfile $dst | Select-String "SHA256:" | Select-Object -First 1).ToString().Trim()
  Write-Host "SIGNED OK | $f | size=$((Get-Item $dst).Length) | aab_sha256=$sha | cert_$cert"
}

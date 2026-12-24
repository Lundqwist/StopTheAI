<#
.SYNOPSIS
  Builds the signed x64 MSIX of StopTheAI and puts it, the public certificate and the install steps in one folder,
  plus a zip of the game that runs without installing.

.DESCRIPTION
  1. Imports the assets and runs the tests.
  2. Exports the "Windows Desktop" preset (release; needs the Godot export templates).
  3. Packs it with packaging\AppxManifest.xml and the logos in packaging\Assets (makeappx).
  4. Signs it with the CN=Lundqwist code-signing certificate from Cert:\CurrentUser\My, by thumbprint (signtool).
     The private key stays in the certificate store; nothing secret is written anywhere.
  5. Copies the .msix, StopTheAI.cer and INSTALL.txt into the output folder.
  The zip holds the exported game and packaging\README-zip.txt (as README.txt).

.PARAMETER Version
  Four-part package version, for example 1.0.1.0. Raise it for every update, or Windows will not update the game.

.PARAMETER OutDir
  The output folder. Default: build\windows in the repo (git-ignored). Files already there are replaced,
  others are left alone.

.PARAMETER SkipTests
  Don't run the tests first.
#>
[CmdletBinding()]
param(
    [string]$Version = '1.0.0.0',
    [string]$OutDir,
    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $repo 'build\windows' }
$cer = Join-Path $PSScriptRoot 'StopTheAI.cer'
$codeSigning = '1.3.6.1.5.5.7.3.3'
if ($Version -notmatch '^\d+\.\d+\.\d+\.\d+$') { throw "Version must have four parts, for example 1.0.0.0 (got $Version)." }

$kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
$tools = Get-ChildItem $kits -Directory | Where-Object { $_.Name -match '^10\.' } | Sort-Object Name -Descending |
    ForEach-Object { Join-Path $_.FullName 'x64' } | Where-Object { (Test-Path (Join-Path $_ 'makeappx.exe')) -and (Test-Path (Join-Path $_ 'signtool.exe')) } |
    Select-Object -First 1
if (-not $tools) { throw 'makeappx.exe and signtool.exe are not installed (Windows SDK).' }

$cert = Get-ChildItem Cert:\CurrentUser\My |
    Where-Object { $_.Subject -eq 'CN=Lundqwist' -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) -and
        ($_.EnhancedKeyUsageList | Where-Object { $_.ObjectId -eq $codeSigning }) } |
    Sort-Object NotAfter -Descending | Select-Object -First 1
if (-not $cert) { throw 'No CN=Lundqwist code-signing certificate with a private key in Cert:\CurrentUser\My.' }

# The certificate that is shared must be the one that signs, or the other PC would not trust the package.
$public = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $cer
if ($public.Thumbprint -ne $cert.Thumbprint) { throw "packaging\StopTheAI.cer ($($public.Thumbprint)) is not the signing certificate ($($cert.Thumbprint))." }

# Godot writes to stderr also when all is well, so only the exit code counts.
function Invoke-Godot {
    $ErrorActionPreference = 'Continue'
    & godot --headless --path $repo @args | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "godot $args failed with exit code $LASTEXITCODE." }
}

Invoke-Godot --import
if (-not $SkipTests) { Invoke-Godot --script res://tests/run_tests.gd }

$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("stoptheai-msix-" + [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Force (Join-Path $stage 'Assets') | Out-Null
    Write-Host 'Exporting...'
    $exe = Join-Path $stage 'StopTheAI.exe'
    Invoke-Godot --export-release 'Windows Desktop' $exe
    if (-not (Test-Path $exe)) { throw 'The export made no StopTheAI.exe.' }
    # The console wrapper is only for debugging.
    Get-ChildItem $stage -Filter *.console.exe | Remove-Item

    New-Item -ItemType Directory -Force $OutDir | Out-Null
    $zip = Join-Path $OutDir "StopTheAI_${Version}_x64.zip"
    $readme = Join-Path $stage 'README.txt'
    Copy-Item (Join-Path $PSScriptRoot 'README-zip.txt') $readme
    Compress-Archive -Path $exe, $readme -DestinationPath $zip -Force
    Remove-Item $readme

    Copy-Item (Join-Path $PSScriptRoot 'Assets\*.png') (Join-Path $stage 'Assets')
    (Get-Content (Join-Path $PSScriptRoot 'AppxManifest.xml') -Raw).Replace('@VERSION@', $Version) |
        Set-Content -Encoding utf8 (Join-Path $stage 'AppxManifest.xml')

    $msix = Join-Path $OutDir "StopTheAI_${Version}_x64.msix"

    Write-Host 'Packing...'
    & (Join-Path $tools 'makeappx.exe') pack /d $stage /p $msix /o /nv
    if ($LASTEXITCODE -ne 0) { throw 'makeappx failed.' }

    Write-Host 'Signing...'
    & (Join-Path $tools 'signtool.exe') sign /fd SHA256 /sha1 $cert.Thumbprint /s My $msix
    if ($LASTEXITCODE -ne 0) { throw 'signtool failed.' }
}
finally {
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
}

$signature = Get-AuthenticodeSignature $msix
if (-not $signature.SignerCertificate -or $signature.SignerCertificate.Thumbprint -ne $cert.Thumbprint) { throw "$msix is not signed with $($cert.Thumbprint)." }

Copy-Item $cer $OutDir
Copy-Item (Join-Path $PSScriptRoot 'INSTALL.txt') $OutDir

Write-Host ''
Write-Host "Done: $OutDir"
Get-ChildItem $OutDir | ForEach-Object { Write-Host ("  {0}  ({1:N1} MB)" -f $_.Name, ($_.Length / 1MB)) }

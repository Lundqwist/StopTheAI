# Builds the Blender models into assets/models. Usage: tools\build_assets.ps1 [-Out assets\models]
param([string]$Out = "assets/models")

$root = Split-Path -Parent $PSScriptRoot
$blender = $env:BLENDER
if (-not $blender) {
    $cmd = Get-Command blender -ErrorAction SilentlyContinue
    if ($cmd) { $blender = $cmd.Source }
}
if (-not $blender) {
    $found = Get-ChildItem "C:\Program Files\Blender Foundation\Blender *\blender.exe" -ErrorAction SilentlyContinue |
        Sort-Object FullName | Select-Object -Last 1
    if ($found) { $blender = $found.FullName }
}
if (-not $blender) { throw "Blender not found. Set the BLENDER environment variable to blender.exe." }

Push-Location $root
try {
    & $blender --background --python tools/blender/build_assets.py -- --out $Out
    if ($LASTEXITCODE -ne 0) { throw "Blender failed with exit code $LASTEXITCODE" }
} finally {
    Pop-Location
}

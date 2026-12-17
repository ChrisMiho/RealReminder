# Copies the addon from this repo into the game's AddOns folder so it can be tested with /reload.
# Usage:  powershell -File scripts/install.ps1 [-AddOnsPath <path>]
param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$libNames = "LibStub", "CallbackHandler-1.0", "LibDataBroker-1.1", "LibDBIcon-1.0"

if (-not (Test-Path $AddOnsPath)) { throw "AddOns folder not found: $AddOnsPath" }

# Libs/ is not committed (the release packager downloads it). For local testing,
# borrow the copies another installed addon already ships.
$libs = Join-Path $repo "Libs"
foreach ($name in $libNames) {
    $target = Join-Path $libs $name
    if (Test-Path $target) { continue }
    $source = Get-ChildItem $AddOnsPath -Directory |
        Where-Object { $_.Name -ne "RealReminder" } |
        ForEach-Object { Join-Path $_.FullName "Libs\$name" } |
        Where-Object { Test-Path (Join-Path $_ "$name.lua") } |
        Select-Object -First 1
    if (-not $source) { Write-Warning "No installed addon provides $name; the minimap icon will be unavailable."; continue }
    New-Item -ItemType Directory -Force $libs | Out-Null
    Copy-Item $source $target -Recurse
    Write-Host "Borrowed $name from $source"
}

Push-Location $repo
try {
    & luajit scripts/check.lua
    if ($LASTEXITCODE -ne 0) { throw "Checks failed; nothing was installed." }
} finally { Pop-Location }

$dest = Join-Path $AddOnsPath "RealReminder"
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item (Join-Path $repo "*.toc"), (Join-Path $repo "*.lua"), (Join-Path $repo "LICENSE") $dest
if (Test-Path $libs) { Copy-Item $libs $dest -Recurse }

Write-Host "Installed to $dest - type /reload in game."

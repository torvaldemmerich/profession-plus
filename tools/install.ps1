# Mirror the workspace addon into the game's AddOns folder (maintainer tool; players install the folder by hand).
# Usage: pwsh tools/install.ps1 [-GameDir C:\Games\CoaCore]
# Replaces Interface\AddOns\ProfessionPlus completely; settings live in WTF\ and are kept.
param(
    [string]$GameDir = "C:\Games\CoaCore"
)
$ErrorActionPreference = "Stop"

$name = "ProfessionPlus"
$source = Join-Path $PSScriptRoot "..\$name" | Resolve-Path
$addons = Join-Path $GameDir "Interface\AddOns"
$target = Join-Path $addons $name

if (-not (Test-Path (Join-Path $source "$name.toc"))) { throw "No $name.toc in $source" }
if (-not (Test-Path $addons)) { throw "AddOns folder not found: $addons" }

robocopy $source $target /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE" }

$version = (Select-String -Path (Join-Path $source "$name.toc") -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value
Write-Output "Installed $name $version to $target"

<#
.SYNOPSIS
    Installs a customized winre.wim onto the current machine.

.DESCRIPTION
    Run as Administrator on each managed laptop (or push via MDM script).
    Disables WinRE, replaces winre.wim, re-registers it, and re-enables.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Winre
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Winre)) { throw "Not found: $Winre" }

$dest = 'C:\Windows\System32\Recovery'
if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest | Out-Null }

Write-Host "Disabling current WinRE..."
& reagentc /disable | Out-Null

Copy-Item $Winre (Join-Path $dest 'Winre.wim') -Force

Write-Host "Registering new WinRE..."
& reagentc /setreimage /path $dest | Out-Null
& reagentc /enable | Out-Null
& reagentc /info

<#
.SYNOPSIS
    Patches a copy of winre.wim to auto-launch the Company Secure Reset
    orchestrator instead of the default WinRE menu.

.DESCRIPTION
    Run this on a technician workstation with the Windows ADK + WinPE
    add-on installed. It:
      1. Mounts winre.wim
      2. Adds WMI / NetFX / Scripting / PowerShell / StorageWMI packages
      3. Installs the required storage / NIC drivers (optional)
      4. Copies CompanyReset\ into the image (fallback if USB is absent)
      5. Overwrites Startnet.cmd to run Start-Reset.ps1
      6. Commits + unmounts
    The resulting winre.wim is deployed to every managed laptop with
    reagentc /setreimage + reagentc /enable.

.PARAMETER SourceWim
    Path to the stock winre.wim (extract from a matching Windows ISO).

.PARAMETER OutputWim
    Path where the customized winre.wim is written.

.PARAMETER AdkRoot
    ADK install root, default: C:\Program Files (x86)\Windows Kits\10

.PARAMETER DriversPath
    Optional folder of .inf drivers to inject (storage / NIC).
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SourceWim,
    [Parameter(Mandatory)][string]$OutputWim,
    [string]$AdkRoot = 'C:\Program Files (x86)\Windows Kits\10',
    [string]$DriversPath,
    [string]$CompanyResetRoot = (Join-Path $PSScriptRoot '..\recovery')
)

$ErrorActionPreference = 'Stop'

$peRoot   = Join-Path $AdkRoot 'Assessment and Deployment Kit\Windows Preinstallation Environment\amd64\WinPE_OCs'
$mount    = Join-Path $env:TEMP 'winre-mount'

if (Test-Path $mount) { Remove-Item $mount -Recurse -Force }
New-Item -ItemType Directory -Path $mount | Out-Null
Copy-Item $SourceWim $OutputWim -Force

Write-Host "Mounting $OutputWim ..."
dism /Mount-Image /ImageFile:$OutputWim /Index:1 /MountDir:$mount

$packages = @(
    'WinPE-WMI.cab',
    'en-us\WinPE-WMI_en-us.cab',
    'WinPE-NetFx.cab',
    'en-us\WinPE-NetFx_en-us.cab',
    'WinPE-Scripting.cab',
    'en-us\WinPE-Scripting_en-us.cab',
    'WinPE-PowerShell.cab',
    'en-us\WinPE-PowerShell_en-us.cab',
    'WinPE-StorageWMI.cab',
    'en-us\WinPE-StorageWMI_en-us.cab',
    'WinPE-DismCmdlets.cab',
    'en-us\WinPE-DismCmdlets_en-us.cab'
)
foreach ($pkg in $packages) {
    $full = Join-Path $peRoot $pkg
    if (-not (Test-Path $full)) { throw "Missing WinPE package: $full" }
    Write-Host "  + $pkg"
    dism /Image:$mount /Add-Package /PackagePath:$full | Out-Null
}

if ($DriversPath -and (Test-Path $DriversPath)) {
    Write-Host "Injecting drivers from $DriversPath ..."
    dism /Image:$mount /Add-Driver /Driver:$DriversPath /Recurse | Out-Null
}

# Fallback copy of CompanyReset payload inside the image so the
# orchestrator can still find its scripts if the USB is very slow to
# enumerate.
$targetCR = Join-Path $mount 'CompanyReset'
if (Test-Path $targetCR) { Remove-Item $targetCR -Recurse -Force }
Copy-Item $CompanyResetRoot $targetCR -Recurse -Force

# Overwrite Startnet.cmd so WinRE auto-runs our orchestrator.
$startnet = Join-Path $mount 'Windows\System32\Startnet.cmd'
@'
@echo off
wpeinit
powershell.exe -NoProfile -ExecutionPolicy Bypass ^
    -File X:\CompanyReset\Scripts\Start-Reset.ps1
'@ | Set-Content -Path $startnet -Encoding Ascii -Force

Write-Host "Committing + unmounting..."
dism /Unmount-Image /MountDir:$mount /Commit

Write-Host ""
Write-Host "Customized WinRE written to: $OutputWim"
Write-Host "Deploy with:"
Write-Host "  reagentc /disable"
Write-Host "  copy $OutputWim C:\Windows\System32\Recovery\Winre.wim"
Write-Host "  reagentc /setreimage /path C:\Windows\System32\Recovery"
Write-Host "  reagentc /enable"

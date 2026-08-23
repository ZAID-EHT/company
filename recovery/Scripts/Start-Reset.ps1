<#
.SYNOPSIS
    Company Secure Reset - WinRE orchestrator.

.DESCRIPTION
    Runs inside the customized Windows Recovery Environment. Verifies
    the authorization token, identifies the target disk, invokes the
    vendor-approved sanitize command, applies the model-specific FFU
    image, verifies the restored Windows partition, and reboots.

    Any unexpected condition -> STOP. This script never guesses.

.NOTES
    Requires: PowerShell + StorageWMI in the WinRE image.
    Called by Startnet.cmd inside the customized winre.wim.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$script:LogLines = @()

function Write-Log {
    param([string]$Message, [string]$Level = 'INFO')
    $stamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    $line  = "[$stamp] [$Level] $Message"
    Write-Host $line
    $script:LogLines += $line
}

function Abort {
    param([string]$Reason)
    Write-Log $Reason 'FATAL'
    Save-Log
    Write-Host ''
    Write-Host '======================================================'
    Write-Host '  RESET ABORTED. No changes were made to the SSD if'
    Write-Host '  this abort happened before the sanitize stage.'
    Write-Host '======================================================'
    Write-Host ''
    Write-Host 'Press any key to reboot.'
    [void][System.Console]::ReadKey($true)
    Restart-Computer -Force
    exit 1
}

function Save-Log {
    if (-not $script:MediaRoot) { return }
    $logDir = Join-Path $script:MediaRoot 'CompanyReset\Logs'
    if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
    $name = "$($script:Serial)-$((Get-Date).ToString('yyyyMMdd-HHmmss')).log"
    $script:LogLines | Set-Content -Path (Join-Path $logDir $name) -Encoding UTF8
}

# --- 1. Locate recovery USB by MEDIA.ID -----------------------------------
Write-Log 'Locating recovery media...'
$media = $null
foreach ($letter in [char[]](67..90)) {   # C..Z
    $path = "$letter`:\CompanyReset\MEDIA.ID"
    if (Test-Path $path) { $media = "$letter`:"; break }
}
if (-not $media) { Abort 'Recovery media not found (no MEDIA.ID marker).' }
$script:MediaRoot = $media
Write-Log "Recovery media: $media"

# --- 2. Read + validate ARMED token ---------------------------------------
$armedPath = Join-Path $media 'CompanyReset\ARMED.txt'
if (-not (Test-Path $armedPath)) {
    Abort 'ARMED.txt not present. Reset was not authorized from Windows.'
}
$armed = Get-Content $armedPath | ForEach-Object {
    if ($_ -match '^\s*([^=]+)=(.*)$') { [pscustomobject]@{ K = $Matches[1].Trim(); V = $Matches[2].Trim() } }
} | Group-Object K -AsHashTable -AsString
$armedSerial = $armed['SERIAL'].V
if (-not $armedSerial) { Abort 'ARMED.txt did not contain a SERIAL entry.' }

# --- 3. Compare against BIOS serial ---------------------------------------
$bios = (Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue)
if (-not $bios) {
    # WinPE Win32_BIOS may need alternate path
    $bios = Get-WmiObject Win32_BIOS -ErrorAction SilentlyContinue
}
if (-not $bios) { Abort 'Unable to read BIOS information from WinRE.' }
$serial = $bios.SerialNumber.Trim()
$script:Serial = $serial
Write-Log "BIOS serial: $serial"

if ($armedSerial -ne $serial) {
    Abort "ARMED serial ($armedSerial) does not match this device ($serial). Wrong laptop?"
}

# --- 4. Look up in approved-device allow-list -----------------------------
$devicesCsv = Join-Path $media 'CompanyReset\Config\Devices.csv'
if (-not (Test-Path $devicesCsv)) { Abort 'Devices.csv not found on recovery media.' }
$device = Import-Csv $devicesCsv | Where-Object { $_.Serial -eq $serial }
if (-not $device) { Abort "Serial $serial is not in the approved device list." }
if ($device -is [array]) { Abort "Serial $serial appears more than once in Devices.csv." }
Write-Log "Approved device: $($device.Model) / image=$($device.Image) / sanitize=$($device.SanitizeProfile)"

$imagePath = Join-Path $media "CompanyReset\Images\$($device.Image)"
if (-not (Test-Path $imagePath)) { Abort "FFU image not found: $imagePath" }

# --- 5. Identify the internal target disk ---------------------------------
Write-Log 'Enumerating disks...'
$allDisks = Get-Disk
foreach ($d in $allDisks) {
    Write-Log ("  Disk {0}: {1} | Bus={2} | Size={3:N0} bytes | Serial={4}" -f `
        $d.Number, $d.FriendlyName, $d.BusType, $d.Size, $d.SerialNumber)
}

$allowedBus = @('Nvme','SATA','RAID','SAS','ATA')
$candidates = $allDisks | Where-Object { $allowedBus -contains "$($_.BusType)" }
$candidates = $candidates | Where-Object { $_.Size -ge 60GB }

if (-not $candidates)            { Abort 'No internal fixed disk detected.' }
if ($candidates.Count -gt 1)     { Abort "Multiple internal disks detected ($($candidates.Count)). Refusing to guess." }
$target = $candidates[0]
Write-Log ("Target disk: #{0} {1} ({2})" -f $target.Number, $target.FriendlyName, $target.BusType)

# Extra safety: never wipe the media we booted from.
$mediaDrive = Get-Partition -DriveLetter $media.TrimEnd(':') -ErrorAction SilentlyContinue
if ($mediaDrive -and $mediaDrive.DiskNumber -eq $target.Number) {
    Abort 'Target disk is the same disk as the recovery media. Refusing.'
}

# --- 6. Sanitize ----------------------------------------------------------
$sanitizeDispatcher = Join-Path $media 'CompanyReset\Tools\Sanitize\Invoke-Sanitize.ps1'
if (-not (Test-Path $sanitizeDispatcher)) { Abort 'Sanitize dispatcher missing.' }

Write-Log "Invoking sanitize profile: $($device.SanitizeProfile)"
try {
    & $sanitizeDispatcher -Profile $device.SanitizeProfile -DiskNumber $target.Number -Disk $target
    if ($LASTEXITCODE -ne 0) { Abort "Sanitize failed with exit code $LASTEXITCODE." }
} catch {
    Abort "Sanitize threw: $($_.Exception.Message)"
}
Write-Log 'Sanitize reported success.'

# Consume the ARMED token so a stray reboot cannot re-wipe.
Remove-Item $armedPath -Force -ErrorAction SilentlyContinue

# --- 7. Rescan disks (some sanitize ops reset the controller) -------------
Write-Log 'Rescanning storage...'
'rescan' | & diskpart | Out-Null
Start-Sleep -Seconds 3
$target = Get-Disk -Number $target.Number -ErrorAction SilentlyContinue
if (-not $target) { Abort 'Target disk did not reappear after sanitize.' }

# --- 8. Apply FFU ---------------------------------------------------------
Write-Log "Applying FFU: $imagePath -> PhysicalDrive$($target.Number)"
$applyArgs = @(
    '/Apply-FFU',
    "/ImageFile:$imagePath",
    "/ApplyDrive:\\.\PhysicalDrive$($target.Number)"
)
$dism = Start-Process -FilePath 'DISM.exe' -ArgumentList $applyArgs -Wait -PassThru -NoNewWindow
if ($dism.ExitCode -ne 0) { Abort "DISM /Apply-FFU failed with exit code $($dism.ExitCode)." }
Write-Log 'FFU applied.'

# --- 9. Verify Windows partition ------------------------------------------
Write-Log 'Verifying restored Windows partition...'
'rescan' | & diskpart | Out-Null
Start-Sleep -Seconds 2

$windowsFound = $false
$windowsVolume = $null
foreach ($p in (Get-Partition -DiskNumber $target.Number -ErrorAction SilentlyContinue)) {
    $letter = $p.DriveLetter
    if (-not $letter) { continue }
    if (Test-Path "$letter`:\Windows\System32\ntoskrnl.exe") {
        $windowsFound = $true
        $windowsVolume = "$letter`:"
        break
    }
}
if (-not $windowsFound) { Abort 'Restored Windows partition not detected after FFU apply.' }
Write-Log "Windows volume: $windowsVolume"

# --- 10. Repair boot files (belt-and-braces; FFU usually carries them) ----
try {
    Write-Log 'Refreshing boot configuration via BCDBoot...'
    & bcdboot "$windowsVolume\Windows" /f UEFI | Out-Null
} catch {
    Write-Log "BCDBoot warning: $($_.Exception.Message)" 'WARN'
}

# --- 11. Save log + reboot ------------------------------------------------
Write-Log 'Reset complete. Rebooting.'
Save-Log

Start-Sleep -Seconds 3
& wpeutil reboot

<#
.SYNOPSIS
    Company post-install configuration - runs from SetupComplete.cmd
    in SYSTEM context on the freshly deployed machine.
#>

$ErrorActionPreference = 'Continue'
$log = 'C:\Company\Logs\Configure-PC.ps1.log'
Start-Transcript -Path $log -Append -Force | Out-Null

Write-Host "== Configure-PC.ps1 starting =="

# --- Rename computer based on BIOS serial ---------------------------------
try {
    $serial = (Get-CimInstance Win32_BIOS).SerialNumber.Trim()
    if ($serial) {
        $newName = ('CO-{0}' -f $serial).Substring(0, [Math]::Min(15, ('CO-{0}' -f $serial).Length))
        if ($env:COMPUTERNAME -ne $newName) {
            Write-Host "Renaming computer -> $newName"
            Rename-Computer -NewName $newName -Force -ErrorAction Stop
        }
    }
} catch { Write-Warning "Rename failed: $_" }

# --- Firewall baseline ----------------------------------------------------
try {
    Set-NetFirewallProfile -Profile Domain,Public,Private -Enabled True -ErrorAction Stop
} catch { Write-Warning "Firewall config failed: $_" }

# --- Disable consumer content on Start / Windows Spotlight ---------------
try {
    $cdm = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'
    if (-not (Test-Path $cdm)) { New-Item -Path $cdm -Force | Out-Null }
    Set-ItemProperty -Path $cdm -Name 'DisableWindowsConsumerFeatures' -Type DWord -Value 1
} catch { Write-Warning "Consumer content policy failed: $_" }

# --- Enable BitLocker (only if TPM present + drive not already encrypted)
try {
    $tpm = Get-Tpm -ErrorAction Stop
    if ($tpm.TpmPresent -and $tpm.TpmReady) {
        $vol = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction Stop
        if ($vol.ProtectionStatus -eq 'Off') {
            Write-Host "Enabling BitLocker (XtsAes256, TPM protector)..."
            Enable-BitLocker -MountPoint 'C:' `
                -EncryptionMethod XtsAes256 `
                -UsedSpaceOnly:$false `
                -TpmProtector -ErrorAction Stop | Out-Null
            Add-BitLockerKeyProtector -MountPoint 'C:' `
                -RecoveryPasswordProtector -ErrorAction Stop | Out-Null
            # MDM should escrow the recovery key. Do not print it to log.
        }
    } else {
        Write-Warning "TPM not ready; skipping BitLocker."
    }
} catch { Write-Warning "BitLocker step failed: $_" }

Write-Host "== Configure-PC.ps1 done =="
Stop-Transcript | Out-Null

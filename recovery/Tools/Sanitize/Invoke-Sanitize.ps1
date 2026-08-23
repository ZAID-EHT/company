<#
.SYNOPSIS
    Sanitize dispatcher - routes to the vendor-specific sanitize wrapper.

.DESCRIPTION
    Called from Start-Reset.ps1 with:
      -Profile        The SanitizeProfile column from Devices.csv
      -DiskNumber     Windows disk number of the target
      -Disk           The Get-Disk object for the target

    Each profile below is a STUB. Populate the marked section with the
    vendor-approved sanitize command for the SSDs you actually deploy.
    Do NOT ship this to production with stubs still in place.

    Every profile MUST:
      - Verify sanitize actually completed
      - Exit with $LASTEXITCODE 0 on success
      - Throw or return non-zero on any failure - never fall through
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Profile,
    [Parameter(Mandatory)][int]$DiskNumber,
    [Parameter(Mandatory)]$Disk
)

$ErrorActionPreference = 'Stop'
$toolsRoot = Split-Path -Parent $PSCommandPath

function Fail([string]$msg) {
    Write-Host "SANITIZE FAIL: $msg" -ForegroundColor Red
    $global:LASTEXITCODE = 2
    exit 2
}

function Ok() { $global:LASTEXITCODE = 0 }

Write-Host "Sanitize profile: $Profile"
Write-Host "Target disk    : $DiskNumber ($($Disk.FriendlyName))"

switch ($Profile) {

    'SamsungNVMe' {
        # -----------------------------------------------------------------
        # TODO: replace with Samsung-approved sanitize command.
        # Typical: nvme-cli sanitize with crypto-erase, or Samsung Magician
        # DC CLI equivalent.
        #   & "$toolsRoot\nvme.exe" sanitize "\\.\PhysicalDrive$DiskNumber" `
        #       --sanact=4    # 4 = cryptographic erase (per NVMe spec)
        #   Poll `nvme sanitize-log` until SSTAT reports success.
        # -----------------------------------------------------------------
        Fail 'SamsungNVMe sanitize command not yet configured. Populate Invoke-Sanitize.ps1 and re-run.'
    }

    'MicronNVMe' {
        # TODO: replace with `msecli` secure-erase / sanitize invocation.
        Fail 'MicronNVMe sanitize command not yet configured.'
    }

    'WDNVMe' {
        # TODO: replace with WD Dashboard CLI / nvme-cli sanitize invocation.
        Fail 'WDNVMe sanitize command not yet configured.'
    }

    'GenericNVMeSanitize' {
        # Generic NVMe fallback using nvme-cli shipped alongside this script.
        $nvme = Join-Path $toolsRoot 'nvme.exe'
        if (-not (Test-Path $nvme)) { Fail 'nvme.exe not present in Tools\Sanitize.' }

        $device = "\\.\PhysicalDrive$DiskNumber"
        Write-Host "Issuing NVMe sanitize (crypto-erase) on $device"

        # sanact=4 -> Crypto Erase (NVMe spec). Change to 2 for Block Erase
        # if the controller does not support Crypto Erase.
        $proc = Start-Process -FilePath $nvme `
            -ArgumentList @('sanitize', $device, '--sanact=4') `
            -Wait -PassThru -NoNewWindow
        if ($proc.ExitCode -ne 0) { Fail "nvme sanitize returned $($proc.ExitCode)" }

        # Poll sanitize-log until SPROG=0xFFFF (complete) and SSTAT indicates success.
        $deadline = (Get-Date).AddMinutes(10)
        do {
            Start-Sleep -Seconds 2
            $logOut = & $nvme sanitize-log $device 2>&1
            $done   = $logOut -match 'Sanitize Progress\s*:\s*65535' -or `
                      $logOut -match 'SPROG\s*:\s*0xFFFF'
            $failed = $logOut -match 'Sanitize Status\s*:.*fail' -or `
                      $logOut -match 'SSTAT.*fail'
            if ($failed) { Fail "nvme sanitize-log reports failure: `n$logOut" }
        } until ($done -or (Get-Date) -gt $deadline)

        if (-not $done) { Fail 'Sanitize did not complete before timeout.' }
        Ok
        return
    }

    'TCGOpal' {
        # TODO: replace with `sedutil-cli` PSID revert or equivalent.
        Fail 'TCGOpal sanitize command not yet configured.'
    }

    default {
        Fail "Unknown SanitizeProfile: $Profile"
    }
}

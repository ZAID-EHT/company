# Build guide - Company Secure Reset

For the engineer building the reset system for the first time.

## Prerequisites

- A Windows technician workstation with:
  - Windows ADK
  - Windows PE add-on for ADK
- A reference laptop of each hardware model you will support.
- A recovery USB (64 GB+ USB 3.2 SSD recommended).
- The exact SSD model in each laptop (drives sanitize command choice).

## 1. Build the reference image

On a reference laptop, install Windows 11 + company apps.

Copy into the reference machine:

```
image-build\unattend\unattend.xml
  -> C:\Windows\Panther\unattend.xml

image-build\setup-complete\SetupComplete.cmd
  -> C:\Windows\Setup\Scripts\SetupComplete.cmd

image-build\setup-complete\Configure-PC.ps1
  -> C:\Company\Scripts\Configure-PC.ps1
```

Then generalize:

```
C:\Windows\System32\Sysprep\Sysprep.exe /generalize /oobe /shutdown
```

## 2. Capture the FFU

Boot the reference laptop into WinPE (`copype amd64 C:\Pe`, burn, boot).
Attach the recovery USB (assume `E:`) and run:

```
X:\Capture-FFU.cmd HP650G5
```

(from `image-build\scripts\Capture-FFU.cmd`). Repeat per hardware model.

Copy each `.ffu` to `recovery\Images\` on the USB.

## 3. Customize WinRE

On the technician workstation:

```
.\winre-customize\Customize-WinRE.ps1 `
    -SourceWim  D:\Sources\winre.wim `
    -OutputWim  C:\Build\Company-WinRE.wim `
    -DriversPath C:\Build\Drivers
```

(Extract stock `winre.wim` from a matching Windows install/ISO first.)

## 4. Prepare the recovery USB

Two partitions:

| Partition | FS    | Label         | Contents                        |
| --------- | ----- | ------------- | ------------------------------- |
| 1         | FAT32 | WINPE         | Bootable WinPE (from `copype`)  |
| 2         | NTFS  | COMPANYRESET  | Everything under `recovery\`    |

Also copy `launcher\SECURE-RESET.bat` to the root of the NTFS partition
for admin convenience.

## 5. Deploy customized WinRE to every managed laptop

On each laptop (or push via MDM):

```
.\winre-customize\Deploy-WinRE.ps1 -Winre .\Company-WinRE.wim
```

This is what makes step 6 in the Operator guide work without touching
the boot menu.

## 6. Wire the sanitize profiles

Populate `recovery\Tools\Sanitize\Invoke-Sanitize.ps1` with the vendor
commands for the SSDs actually installed in your laptops. See
`recovery\Tools\Sanitize\README.md`.

## 7. Populate Devices.csv

Replace the `EXAMPLE-` rows in `recovery\Config\Devices.csv` with the
real BIOS serials, hardware models, image filenames, and sanitize
profiles. Keep this file under change control.

## 8. Smoke-test on a scratch laptop

Do not point this system at a real user's machine until you have run
the full flow end-to-end on a spare laptop of every model, verified the
sanitize log, and verified the restored Windows lands at the login
screen without prompts.

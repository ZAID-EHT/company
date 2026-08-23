# Company Secure Reset System

A one-touch Windows secure reset and reimaging system for company laptops.

## Flow

```
Admin runs SECURE-RESET.bat  →  types laptop serial once  →  reboot
    →  Custom WinRE launches automatically
    →  Approved-device check  →  secure SSD sanitize  →  FFU restore
    →  Reboot  →  Unattended Windows setup  →  Login screen
```

Target duration: ~3-6 minutes on modern NVMe hardware.

## Repository layout

```
launcher/                Windows launcher .bat (runs in the OS being wiped)
recovery/                Files that live on the recovery USB (NTFS partition)
  Scripts/               PowerShell recovery orchestrator (runs inside WinRE)
  Config/                Devices.csv - approved-device allow-list
  Tools/Sanitize/        Vendor sanitize wrappers (per SSD family)
  Images/                *.ffu images captured per hardware model
image-build/             Files baked into the reference Windows image
  unattend/              unattend.xml consumed by Windows Setup
  setup-complete/        SetupComplete.cmd + PowerShell post-install
  scripts/               DISM capture / apply helpers
winre-customize/         Scripts that patch winre.wim to auto-run the reset
docs/                    Operator + build documentation
```

## Build order

1. Build reference image (`image-build/`)  → capture `Company-Windows-<Model>.ffu`.
2. Build WinPE + patch WinRE (`winre-customize/`).
3. Prepare recovery USB (FAT32 boot + NTFS payload) with `recovery/` contents.
4. Deploy customized `winre.wim` to every managed laptop.
5. Distribute `launcher/SECURE-RESET.bat` to admins.

See `docs/OPERATOR.md` and `docs/BUILD.md`.

## Safety rails

- Requires Administrator + explicit serial-number confirmation.
- Approved-device allow-list (`Devices.csv`) — refuses unknown serials.
- Refuses to touch USB / removable / SD storage.
- Requires exactly one internal target disk.
- Aborts on any sanitize failure — never restores over an un-sanitized SSD.
- Verifies restored Windows partition before rebooting.
- Writes an audit log per run to the recovery USB.

## SSD sanitize wiring

`recovery/Tools/Sanitize/` contains a dispatcher plus stubs per profile
(`SamsungNVMe`, `MicronNVMe`, `WDNVMe`, `GenericNVMeSanitize`, `TCGOpal`).
Populate the stubs with the vendor-approved command for the SSD models
you actually deploy. Do not ship this system to production until every
profile in `Devices.csv` has a wired sanitize command.

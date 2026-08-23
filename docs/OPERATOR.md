# Operator guide - Company Secure Reset

For the IT admin holding the recovery USB.

## What you need

- The company recovery USB.
- The laptop, plugged in to mains power.
- Two minutes of attention (the rest is automatic).

## Steps

1. Plug the recovery USB into the laptop.
2. Open the USB in File Explorer, right-click `SECURE-RESET.bat`, choose
   **Run as administrator**.
3. Confirm the serial number shown matches the sticker on the laptop.
4. Type the serial number to confirm.
5. The laptop reboots automatically. Do not touch it.
6. Windows Recovery starts, sanitizes the SSD, restores Windows, and
   reboots again.
7. Windows finishes setup on its own and lands at the login screen.

Expected total time: ~3-6 minutes on modern NVMe hardware.

## If something goes wrong

- **"Serial ... is not in the approved device list"** - the laptop is
  not registered. Contact whoever maintains `Devices.csv` on the USB.
- **"RESET ABORTED"** on the recovery screen - press any key to reboot.
  The SSD is untouched *unless* the abort message came after
  "Sanitize reported success". Take the laptop to the IT bench.
- **Machine sits at Windows Recovery menu** - the customized WinRE is
  not installed on this laptop. Follow `docs/BUILD.md` step 5.
- **Sanitize failed** - the recovery script will not overwrite an
  un-sanitized SSD. This is intentional. Escalate.

Every run writes a log to `\CompanyReset\Logs\` on the recovery USB.
Keep that log if you need to escalate.

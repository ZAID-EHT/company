# Sanitize wrappers

Every SSD family that appears in `Config/Devices.csv` must have a matching
profile in `Invoke-Sanitize.ps1`. Profiles are stubs on purpose — the
correct sanitize command is vendor- and firmware-specific, and shipping
the wrong one silently is worse than shipping nothing.

## To wire a profile

1. Get the SSD model + firmware. In Windows: `Get-PhysicalDisk | fl`.
2. Read the vendor's Sanitize / Secure Erase documentation. Preferred
   mechanisms, in order:
   - NVMe Cryptographic Erase (`nvme sanitize --sanact=4`)
   - NVMe Block Erase (`nvme sanitize --sanact=2`)
   - TCG/Opal PSID revert (`sedutil-cli --PSIDrevert`)
   - Vendor CLI (Samsung Magician DC, Micron `msecli`, WD Dashboard CLI)
3. Drop the CLI binary (and any required DLLs) into this folder.
4. Replace the `Fail ...` line in the matching `switch` branch with the
   real invocation.
5. Verify completion by polling the sanitize status log — do NOT rely on
   exit code alone.
6. Test on a scratch device before adding real serials to `Devices.csv`.

## Verification target

NIST SP 800-88 Rev. 2 "Purge" — recovery infeasible with state-of-the-art
laboratory techniques. Cryptographic Erase on a self-encrypting drive is
the fastest path if BitLocker was enabled from day one.

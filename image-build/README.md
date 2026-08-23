# Reference image build

Files that live *inside* the reference Windows install before it becomes
an FFU.

## Layout inside the reference machine

| File in this repo                              | Deploy to on the reference PC                  |
| ---------------------------------------------- | ---------------------------------------------- |
| `unattend/unattend.xml`                        | `C:\Windows\Panther\unattend.xml`              |
| `setup-complete/SetupComplete.cmd`             | `C:\Windows\Setup\Scripts\SetupComplete.cmd`   |
| `setup-complete/Configure-PC.ps1`              | `C:\Company\Scripts\Configure-PC.ps1`          |

Then, on the reference PC as Administrator:

```
C:\Windows\System32\Sysprep\Sysprep.exe /generalize /oobe /shutdown
```

Boot the machine into WinPE and run `scripts/Capture-FFU.cmd <Model>`.

## Notes

- Do NOT store real passwords or MDM secrets in `unattend.xml`.
- Do NOT bake per-device identities into the image; let SetupComplete +
  MDM enroll each specific machine after deployment.
- `Configure-PC.ps1`'s BitLocker step assumes MDM will escrow the
  recovery key. Confirm your MDM policy actually escrows before rolling
  this out.

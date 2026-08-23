# FFU images

Place captured Full Flash Update (`.ffu`) images here, one per hardware
model. The filename must match the `Image` column in `Config/Devices.csv`.

Capture procedure lives in `image-build/scripts/Capture-FFU.cmd`.

Example layout after building:

```
Images/
├── HP650G5.ffu
├── Dell5420.ffu
└── ThinkPadE14.ffu
```

These files are large (typically 8-25 GB) and are **not** stored in git.
Distribute them by copying onto the recovery USB's NTFS partition.

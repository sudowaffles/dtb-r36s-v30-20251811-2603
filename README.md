# R36S V30 Panel 4 DTBs

**English** · **[Bahasa Indonesia](README.id.md)**

Device trees for **one** handheld only:

**Game Console R36S V30 2025-11-18 Panel 4** (PCB silkscreen **2603**)

`2603` is a factory lot stamp on the motherboard, not a Device Tree property. This pack was tested on that unit. Another board printed 2603 is not automatically the same if the panel or radios differ.

Tested on:

- [dArkOSen 08152026](https://github.com/djparentx/dArkOSen-R36S/releases/tag/08152026)
- [dArkOSen 08312026](https://github.com/djparentx/dArkOSen-R36S/releases/tag/08312026)

> **This is not a universal R36S DTB.**
>
> Other revisions (V12, V21, V22, Y02, HL-R36H, Panel 0, and so on) need their own files. Installing these on the wrong device can blank the screen.

## Download

Click to download. Do not rename the files.

- [rk3326-r36s-linux.dtb](https://github.com/sudowaffles/r36s-v30-panel4-dtb/raw/main/dtb/rk3326-r36s-linux.dtb) (kernel)
- [rg351mp-uboot.dtb](https://github.com/sudowaffles/r36s-v30-panel4-dtb/raw/main/dtb/rg351mp-uboot.dtb) (U-Boot)

## Install

1. Open the SD card **BOOT** partition on a computer.
2. Back up the current `rk3326-r36s-linux.dtb` and `rg351mp-uboot.dtb` (copy them somewhere safe).
3. Put the two downloaded files onto BOOT. Names must stay exactly:
   - `rk3326-r36s-linux.dtb`
   - `rg351mp-uboot.dtb`
4. Eject the card, put it back in the console, and power on.

## Rollback

Copy your backups back onto BOOT, replacing the two files above.

## Hardware tests

All items below passed on a V30 2025-11-18 Panel 4 unit (PCB **2603**) running dArkOSen 08152026 and 08312026.

| Test | Status |
| --- | --- |
| U-Boot logo and kernel boot | Passed ✅ |
| Panel 640×480, no flicker | Passed ✅ |
| Backlight | Passed ✅ |
| Three warm reboots | Passed ✅ |
| Speaker (audible below 40%) | Passed ✅ |
| Headphone jack detect | Passed ✅ |
| Volume rocker | Passed ✅ |
| Analog sticks (no drift at rest) | Passed ✅ |
| Face buttons, D-pad, shoulders, Start/Select | Passed ✅ |
| Wi-Fi scan and connect | Passed ✅ |
| Sleep and wake (display, input, Wi-Fi) | Passed ✅ |
| Second SD slot (SD2) | Passed ✅ |
| USB / OTG storage | Passed ✅ |
| Charge detect and battery level | Passed ✅ |
| ~15 min 3D / PortMaster load | Passed ✅ |
| Status LED | Passed ✅ |
| Clean shutdown | Passed ✅ |

## Rebuild (optional)

If you have [`dtc`](https://git.kernel.org/pub/scm/utils/dtc/dtc.git) and want to rebuild from source: `make`.

## License

GPL-2.0-only. See [LICENSE](LICENSE).

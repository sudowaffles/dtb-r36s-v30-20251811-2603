# Release Notes — Validated 60 Hz Build

Release date: 2026-12-13
Board: R36S V30, 2025-11-18, PCB lot 2603
Kernel: vendor Rockchip 4.4.189
Status: GO FOR RELEASE (QA sign-off)

## Artifacts

| File | Required | MD5 |
|---|---|---|
| `rk3326-r36s-linux.dtb` | Yes | `c2413bf62ee5994c6acc16451f279b70` |
| `rg351mp-uboot.dtb` | Yes | `37f12e8af0c3648ea6133d1601d53875` |
| `boot.ini` | Yes, for dArkOSen | `a5c0969f8715444c2849657e75537c84` |

QA was performed on kernel `70cb8885` + U-Boot `37f12e8a`, and both deployed DTBs matched the build artifacts. A post-QA source correction changed one unused string, `led-low-color`, from `blue` to `green`; the current kernel hash is `c2413bf6`. All compile and patcher checks pass, and `make diff` against the QA binary shows only that string.

Reference stock files for rollback:

| File | MD5 |
|---|---|
| `dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb` | `a5e03533b03de7206364f8339581b4b1` |
| `dtb/r36s/R36S-V30 2025-18-11 2603/rg351mp-uboot.dtb` | `ea8d84c15ffb1c788b31fda245aa1393` |
| `dtb/r36s/R36S-V30 2025-18-11 2603/boot.ini` | `c54fdc8334d648ca18b976f5351ce317` |

## What changed

### Display

- Panel timing restored to the stock V30 values: 29 MHz, H 46/2/44, V 165/2/14, 59.94 Hz.
- The previous active DTB used 58 MHz and 78 Hz with front/back porches inherited from the RG351MP.
- U-Boot timing converted to the same 29 MHz values, so the boot logo no longer switches mode at hand-off.
- The 763-word NV3051D init sequence is unchanged from stock.

### Audio

- Removed `simple-audio-card,routing`. The vendor codec has no analog DAPM widgets, so routing produced `Failed to add route` errors.
- Restored the stock-like external amplifier path: `use-ext-amplifier`, `spk-mute-delay-ms = 50`, `volume-min-db = 32`.
- GPIO116 is deliberately unclaimed. Driving it high mutes the amplifier, so no `spk-ctl-gpios` property is present.
- A 440 Hz stereo test was clean on both channels with no pop and no xruns.

### SD card power

- Restored `uboot_mode` on `vccio_sd` (LDO5) and `vcc_sd` (LDO6), with a 1.8–3.3 V U-Boot range.
- Runtime remains SDR104, 4-bit, 1.8 V signalling, 150 MHz.
- This helps cards that need a 3.3 V initialisation. It does not turn a failing card into a working one.

### Battery

- Shutdown threshold raised from 3000 mV (previous active DTB) to the stock 3300 mV.
- Design capacity 3380 mAh and the stock OCV table are retained.
- The battery percentage jump is a vendor-kernel issue and is **not** fixed by this release. See `docs/battery-gauge.md`.

### LEDs

- GPIO77 is the bicolor power LED: `1` = red, `0` = green, default green.
- Corrected `led-low-color` from the stock `"blue"` to `"green"`, matching the measured colour. The vendor kernel exposes no consumer for this property.
- Removed the bogus GPIO17 `heartbeat` node.
- The separate red charge LED is hardware-driven; GPIO11 is the `rk817_dc_det` input, not an LED.

### Identity and compatibility

- Model string is the stock `R36S-V30 2025-11-18 2603`.
- `chosen.bootargs` is empty; the CFW `boot.ini` supplies the command line.
- The official `dArkOSen_dtb_patcher_v1.2.sh` anchors are intact; `make patcher-dryrun` applies all seven.
- U-Boot loads the DTB by the exact name `rk3326-r36s-linux.dtb`, enforced by `make bootini-check` and the `make install` preflight.

## Validation summary

| Area | Result |
|---|---|
| Automated checks | 12 PASS, 1 known issue (battery gauge) |
| Manual QA | 7 PASS, 1 known issue (headphone jack detect) |
| Overall | 19 PASS, 2 KNOWN ISSUE, 0 FAIL, 0 NOT RUN |
| Cold boot | 10/10 final DTB (13/13 pre-audio) |
| Suspend/resume | 3/3 RTC-wake cycles, about 409 ms resume |
| Display | 640×480p60, 29 MHz, no underflow |
| Audio | 440 Hz stereo, both channels, no pop |
| Input | 17 buttons, 4 axes, volume and power keys |
| Storage | SDR104, 4-bit, 1.8 V, 150 MHz |
| Patcher | 7/7 anchors applied on a temp copy |
| Backlight | 8 → 160 → 8 sweep, no flicker |

Tested configuration:

| Item | Value |
|---|---|
| Firmware | dArkOSen |
| Kernel | `4.4.189`, `#1 SMP Thu Oct 1 02:03:12 UTC 2026` |
| SD card | SanDisk `SB64G`, manfid `0x03`, mmc0 SDR104 |
| Panel | NV3051D, 640×480, 4-lane |
| WiFi | RTL8188ETV USB |

Raw logs: `docs/validation/`. Full report: `docs/qa-report-r36s-v30.md`.

## Known issues

| Issue | Effect | Workaround |
|---|---|---|
| Headphone jack detect | No GPIO or `EV_SW` event; OS cannot see the plug. The jack still mutes the speaker mechanically. | None needed for audio; do not invent a detect pin. |
| Battery gauge | Percentage jumps; `charge_counter` is always 0. | dArkOSen Battery Calibration Tool. |
| CPU cap | Policy max is 1296 MHz via `darkosen-oc`. | Raise only with the official patcher and voltage headroom. |
| OTG gadget | USB gadget mode did not enumerate; host mode works. | Use the WiFi/OTG port switch. |
| `OTG_fix.sh` | Caused a boot failure on this board. | Do not apply it. |
| `vcc_ddr` readback | Reports 500 mV. | DCDC3 feedback artifact; ignore. |
| Rumble | Motor not populated. | No haptics. |
| dArkOS RE | Same vendor kernel, but run-time QA is pending. | Treat as expected-compatible, not fully tested. |

## Upgrade notes

1. Back up `rk3326-r36s-linux.dtb`, `rg351mp-uboot.dtb`, and `boot.ini` to `.bak`, and keep copies off the SD card.
2. Keep the names `rk3326-r36s-linux.dtb` and `rg351mp-uboot.dtb`; `boot.ini` loads the kernel DTB by name.
3. Copy all three new files to the `BOOT` partition and overwrite the old ones.
4. If your image uses a different `root=`, keep your own `boot.ini` instead of the reference file.
5. Reboot and verify:

   ```bash
   md5sum /boot/rk3326-r36s-linux.dtb
   # c2413bf62ee5994c6acc16451f279b70

   cat /proc/device-tree/model
   # R36S-V30 2025-11-18 2603
   ```

## Rollback

Restore `rk3326-r36s-linux.dtb.bak`, `rg351mp-uboot.dtb.bak`, and `boot.ini.bak`. Without backups, use the stock files from the card's `dtb/r36s/` folder. See [troubleshooting.md](troubleshooting.md).

## Scope and license

This is a DTB-only release. It does not modify the kernel, `batteryplus`, the LED scripts, or the CFW. The board device tree is dual-licensed under GPL-2.0-or-later OR MIT, matching its SPDX header. Vendor DTSI files retain their upstream licenses.

This is an unofficial community project with no warranty. Back up before testing.

# R36S V30 Device Tree

A clean, board-specific Linux device tree for the **R36S V30 (2025-11-18, PCB lot 2603)**. It restores the stock 60 Hz NV3051D panel timing, the speaker amplifier path, and 3.3 V SD-card initialisation while staying compatible with the vendor Rockchip 4.4 kernel used by dArkOSen and dArkOS RE.

![Board](https://img.shields.io/badge/board-R36S%20V30%20%C2%B7%20lot%202603-blue)
![Panel](https://img.shields.io/badge/panel-NV3051D%20640%C3%97480-informational)
![Kernel](https://img.shields.io/badge/kernel-4.4.189%20vendor-orange)
![License](https://img.shields.io/badge/license-GPL--2.0%2B%20OR%20MIT-green)

> [!IMPORTANT]
> This is a device tree for **one board revision**, not a universal R36S DTB. Read [Hardware compatibility](#hardware-compatibility) before you copy anything to your SD card.

## The files

| File | Required? | What it is | MD5 |
|---|---|---|---|
| `rk3326-r36s-linux.dtb` | Yes | Kernel device tree | `c2413bf62ee5994c6acc16451f279b70` |
| `rg351mp-uboot-60hz.dtb` | Optional | U-Boot device tree (boot logo timing) | `37f12e8af0c3648ea6133d1601d53875` |

Use the file from the release archive, or build the same DTB with `make dtb`. On the SD card, the U-Boot file must stay named `rg351mp-uboot.dtb` (see [U-Boot DTB](#u-boot-dtb-optional)).

QA signed off kernel `70cb8885` + U-Boot `37f12e8a` on dArkOSen. The current kernel build is `c2413bf6`; the only binary delta is the unused `led-low-color` string (`blue` → `green`), and all compile and patcher checks pass. dArkOS RE uses the same vendor kernel; run-time QA on RE is still pending.

## Hardware compatibility

Supported board:

| Item | Value |
|---|---|
| Model | R36S V30, `2025-11-18`, PCB lot `2603` |
| SoC | Rockchip RK3326 (4× Cortex-A35, Mali-G31 MP2) |
| PMIC | RK817 |
| Panel | NV3051D, 640×480, 4-lane DSI, 29 MHz |
| Storage | SD card only (no eMMC, no SPI NOR) |
| Kernel | Vendor Rockchip 4.4.189 |

### Check your board first

| Check | How | Expected |
|---|---|---|
| Model string | `cat /proc/device-tree/model` | `R36S-V30 2025-11-18 2603` |
| Compatible | `cat /proc/device-tree/compatible` | `rockchip,rk3326-r36s-linux` |
| Untouched stock DTB | `md5sum /boot/rk3326-r36s-linux.dtb` | `a5e03533b03de7206364f8339581b4b1` |
| Board marking | Open the shell and read the PCB | V30 revision, lot `2603` |
| Stock folder | `dtb/r36s/R36S-V30 2025-18-11 2603/` | Present on the stock card |

The stock folder uses the vendor's day/month order (`18-11`); the model string uses ISO order (`2025-11-18`). Both refer to the same board.

**Not supported:** R36S V12, V21, V22, R36S Plus, other 2024–2025 lots, clones such as G80C, and units with a different panel. The DTB is not a drop-in replacement for those boards.

> [!WARNING]
> Copying this DTB to a different board revision, lot, clone, or panel can leave you with a **black screen and no way to boot** until you restore a backup. Back up first, and keep a copy of the original file off the SD card.

## What's fixed

The reference point is the 78 Hz DTB that shipped on some V30 cards (archived under `archive/dtb/V30 2025-11-18 2603/dev (darkosen)`).

| Area | Previous 78 Hz DTB | This DTB |
|---|---|---|
| Panel | 58 MHz, 78 Hz, inherited RG351MP timing | 29 MHz, 59.94 Hz (60 Hz nominal), stock V30 timing |
| Audio | Failing routing, external amp not enabled | Routing removed, `use-ext-amplifier`, GPIO116 left unclaimed |
| SD power | `vcc_sd` capped at 3.0 V, no U-Boot mode | 1.8–3.3 V with `uboot_mode` |
| Battery cutoff | 3000 mV | 3300 mV |
| Power LED | Heartbeat on GPIO17 (no LED there) | GPIO77 bicolor, no fake heartbeat |
| Identity | Hybrid relabel | Stock model string, empty `bootargs` |

In plain English:

- **Display:** the panel runs at the stock 60 Hz timing instead of the inherited 78 Hz timing. With the matching U-Boot DTB, the logo and the kernel use the same mode, so there is no visible mode switch at hand-off. The final DTB passed 10/10 cold boots (13/13 before the audio change).
- **Sound:** the vendor codec cannot use `simple-audio-card,routing`, so that property is removed and the stock external-amplifier path is used. A 440 Hz stereo test played cleanly on both channels. GPIO116 is deliberately unclaimed; driving it high mutes the speaker.
- **SD cards:** the previous DTB removed the U-Boot voltage mode and capped card power at 3.0 V. This DTB restores the stock 1.8 V → 3.3 V U-Boot sequence and 3.3 V card power, which matters for cards that need a 3.3 V initialisation. At run time the card runs at SDR104, 1.8 V, 150 MHz.
- **Battery:** the shutdown threshold is back at 3300 mV instead of 3000 mV, with the stock 3380 mAh design capacity. This is a safer cutoff, not a gauge fix (see [Known limitations](#known-limitations)).
- **LEDs:** the bicolor power LED is GPIO77 (userspace: `1` = red, `0` = green, default green). The bogus GPIO17 heartbeat is gone. A second red charge LED is hardware-driven and has no GPIO or DTB node.
- **Compatibility:** the model string is kept identical to the stock V30 DTB, `bootargs` stays empty, and all seven anchors used by `dArkOSen_dtb_patcher_v1.2.sh` survive (`make patcher-dryrun` passes).
- **Controls:** all 17 gamepad buttons and four analog axes were verified in QA, plus both volume keys and the power key.

## Installation

You only need a file manager for the normal path. The `BOOT` partition is FAT32, so Windows, Linux, and Android can all read and write it.

### Step 0 — back up first

1. Power the console off completely (hold the power button until it shuts down).
2. Put the SD card in your computer or phone.
3. Open the `BOOT` partition.
4. **Copy** `rk3326-r36s-linux.dtb` to `rk3326-r36s-linux.dtb.bak` in the same folder.
5. **Also copy the original file to your computer or phone storage.** A backup that only lives on the same card cannot save you from a corrupted card.

If you plan to replace the U-Boot DTB, back up `rg351mp-uboot.dtb` the same way.

> [!CAUTION]
> Copy, don't move. If you rename the only DTB and the new copy fails, the console has nothing to boot. A copy keeps the original in place until the new file is ready.

### Windows

1. Insert the SD card. Two or three drive letters may appear.
2. Open the `BOOT` drive in File Explorer.
3. Turn on file name extensions: **View → Show → File name extensions**. This prevents accidental names like `rk3326-r36s-linux.dtb.bak.dtb`.
4. Back up the original as described in Step 0.
5. Copy the new `rk3326-r36s-linux.dtb` into `BOOT` and confirm **Replace the file in the destination**.
6. Right-click the `BOOT` drive and choose **Eject**. Wait for the safe-to-remove message.
7. Put the card back in the console and power on.

> [!NOTE]
> Windows may show **"You need to format the disk"** for the Linux `ROOTFS` partition (btrfs). Click **Cancel**. Do not format any partition. The `EASYROMS` partition is exFAT and is normally readable.

### Linux

With a file manager, do the same as the Windows steps: open `BOOT`, copy the original to `.bak`, copy the new DTB in, then eject.

With a terminal:

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT
sudo mkdir -p /mnt/r36s-boot
sudo mount /dev/disk/by-label/BOOT /mnt/r36s-boot

sudo cp -v /mnt/r36s-boot/rk3326-r36s-linux.dtb \
           /mnt/r36s-boot/rk3326-r36s-linux.dtb.bak
sudo cp -v rk3326-r36s-linux.dtb /mnt/r36s-boot/

sync
sudo umount /mnt/r36s-boot
```

If `by-label/BOOT` is ambiguous, use the device name from `lsblk` (for example `/dev/sdb1`).

### Android

1. Power the console off and remove the SD card.
2. Connect the card with a USB-C OTG card reader.
3. Open **Files**, **Material Files**, or **Solid Explorer** and allow access to the USB drive.
4. Open `BOOT` and copy `rk3326-r36s-linux.dtb` to internal storage as a backup.
5. Copy the new DTB into `BOOT` and confirm the overwrite.
6. Eject the drive: **Settings → Storage → USB drive → Eject** (the wording varies by vendor).
7. Remove the reader, put the card back, and power on.

> [!TIP]
> If Android opens a file-transfer prompt, choose **File transfer / MTP**, not charging. Some phones also need the reader connected before the file manager is opened.

### Keep the file name

> [!IMPORTANT]
> Do not rename the installed kernel DTB. U-Boot loads it by name from the line `load mmc 1:1 ${dtb_loadaddr} rk3326-r36s-linux.dtb` in `boot.ini`. A missing name stops the boot at U-Boot; a different name boots a different file.

If you already renamed it, edit that one line in `boot.ini` to match, or rename the file back. `rg351mp-uboot.dtb` is read by the bootloader itself and is **not** referenced in `boot.ini`, so replacing it needs no edit.

### Verify after installation

On the console (terminal or SSH):

```bash
md5sum /boot/rk3326-r36s-linux.dtb
# c2413bf62ee5994c6acc16451f279b70

cat /proc/device-tree/model
# R36S-V30 2025-11-18 2603
```

From a checkout of this repository on the device:

```bash
make bootini-check
```

On Windows, without booting the console:

```bat
certutil -hashfile rk3326-r36s-linux.dtb MD5
```

### U-Boot DTB (optional)

The U-Boot DTB controls the boot logo timing. It is separate from the kernel DTB, and the kernel boots fine without changing it; the logo may still run at 78 Hz and switch when Linux takes over.

1. Back up `rg351mp-uboot.dtb` to `rg351mp-uboot.dtb.bak`.
2. Copy `rg351mp-uboot-60hz.dtb` into `BOOT`.
3. Rename the copy to exactly `rg351mp-uboot.dtb`, replacing the original.
4. Reboot and watch the logo.

> [!WARNING]
> Do not copy the kernel DTB over the U-Boot filename, or the U-Boot filename over the kernel DTB. They are different files. If the console stops booting after a U-Boot change, restore `rg351mp-uboot.dtb.bak`.

If the console will not boot, see [Troubleshooting & recovery](#troubleshooting--recovery).

## Known limitations

These are verified platform or kernel limits. None of them is fixed by editing the DTB.

| Area | Behaviour | What to do |
|---|---|---|
| Headphone detect | GPIO86 never changes state; no `EV_SW` event. Routing is done by a mechanical switch in the jack, so the speaker still mutes on insert, but the OS cannot see the plug. | Keep `hp-det-gpio` for stock parity; do not invent a new pin or polarity. |
| `SPK_HP` path | `SPK_HP` remains the active ALSA playback path. It enables the codec output; it does not select speaker versus headphones. | Expected. The jack switch chooses the transducer. |
| Battery gauge | The vendor `rk817_battery.c` maps 3300–3900 mV linearly, so the percentage jumps (for example 59 → 100 → 62 %) and `charge_counter` is always 0. | Use dArkOSen's Battery Calibration Tool if you want a better reading. The DTB cannot fix it. |
| CPU clock | dArkOSen's `darkosen-oc` policy caps the CPU at 1296 MHz. The stock `boot.ini` also passes `max_cpufreq=1512 boot_cpufreq=1296`. | The DTB alone does not raise the cap. The official patcher may raise the voltage ceiling to 1.4 V for overclocking. |
| OTG | The OTG port works as a USB host for flash drives. USB gadget mode did not enumerate. | Use the dArkOSen `wifi_disable.sh` / `toggle_wifi.sh` port switch for host mode. |
| `OTG_fix.sh` | Its `vcc_host`/GPIO15 and `rumble-gpio`/GPIO0 changes caused a boot failure on this V30. | Do not apply it. Use the WiFi/OTG switch instead. |
| `vcc_ddr` readback | Reports 500 mV. | This is a DCDC3 feedback-mode artifact, not a fault. Never "fix" it from sysfs. |
| Charging LEDs | The red charge LED is hardware-driven and lights whenever the charger is connected. If the power LED is also red, both look red and the indicator is brighter. | Expected. There is no software control for the charge LED. |
| Storage | SD card only. | There is no eMMC or SPI NOR to configure. |
| Rumble | The force-feedback API exists, but the motor is not populated on this unit. | Keep the DTB capability for other users; do not expect haptics. |
| 78 Hz | Not provided. | 60 Hz is the validated default. A 78 Hz profile would need its own validation. |
| dArkOS RE | The DTB is built for the same vendor kernel, but run-time QA on RE is still pending. | Treat RE as "expected to work", not "fully tested". |

## Troubleshooting & recovery

| Symptom | First thing to try |
|---|---|
| Black screen after boot | Wait 30 seconds. If nothing, charge for 30 minutes and retry. Then restore `rk3326-r36s-linux.dtb.bak`. |
| Black screen after a U-Boot change | Restore `rg351mp-uboot.dtb.bak`. |
| Boot stops at U-Boot | The name on the `boot.ini` DTB load line does not match the file. Keep the file named `rk3326-r36s-linux.dtb`, or fix the line. |
| No sound | Raise the volume, plug and unplug headphones, reboot. The amplifier is always on in this DTB; do not add `spk-ctl-gpios`. |
| Headphones do not switch in the UI | Known limitation; the jack still mutes the speaker mechanically. |
| Battery percentage jumps | Known kernel limitation; use the dArkOSen calibration tool. |
| Wi-Fi disappeared after an OTG test | Run `sudo /usr/local/bin/wifi_enable.sh` or reboot. Do not apply `OTG_fix.sh`. |
| Windows asks to format a partition | Click Cancel. It is the Linux `ROOTFS` partition. |

### Restore your backup

1. Power off and put the SD card in your computer.
2. Open `BOOT`.
3. Delete or rename the new `rk3326-r36s-linux.dtb`.
4. Rename `rk3326-r36s-linux.dtb.bak` back to `rk3326-r36s-linux.dtb`.
5. If needed, restore `rg351mp-uboot.dtb.bak` to `rg351mp-uboot.dtb`.
6. Eject, boot.

If you have no backup, the stock card may still contain the original at `dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb` (MD5 `a5e03533…`). Copy that file to `BOOT` and rename it to `rk3326-r36s-linux.dtb`.

> [!CAUTION]
> If the console does not respond at all, do not keep swapping random DTBs from other R36S variants. Re-flash the CFW image instead, then restore your settings.

More detail: [docs/troubleshooting.md](docs/troubleshooting.md).

## Building from source

No cross-compiler is needed. `cpp` preprocesses the DTS and `dtc` compiles it on the device or on any Linux host.

Prerequisites: `make`, `cpp`, `dtc` (tested with 1.7.2), and `curl` if you need to fetch the pinned vendor tree.

```bash
# Debian / Ubuntu
sudo apt install device-tree-compiler make curl

# Fetch the pinned vendor DTSI subset (only needed once)
bash scripts/fetch-vendor.sh

# Build and check
make dtb
make check

# Optional checks
make diff REF="/boot/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb"
make patcher-dryrun
make bootini-check
```

`make patcher-dryrun` runs the official patcher on a temporary copy, so `/boot` is never touched. `make install` runs the `boot.ini` preflight before it writes anything; a dry run is the default unless you pass `CONFIRM=yes`.

There is no `make vendor` target. Use `bash scripts/fetch-vendor.sh`, which reads the commit pinned in `vendor.lock`.

Project layout:

```text
src/        board DTS + pinned vendor DTSI
boot/       reference boot.ini (DTB file-name contract)
build/      generated DTBs and preprocessed DTS (not committed)
scripts/    fetch, check, diff, patcher dry-run, install, runtime checks
docs/       English hardware, QA, and build documentation
archive/    reference DTBs and legacy audit docs (read-only)
vendor.lock pinned vendor commit and file list
```

Full details: [docs/building.md](docs/building.md).

## Community standards

### Reporting an issue

Please include:

- The exact model string from `cat /proc/device-tree/model`.
- A photo or transcription of the board marking (revision and lot).
- CFW name and version, plus `uname -r`.
- SD card brand and model.
- The DTB MD5 you are running (`md5sum /boot/rk3326-r36s-linux.dtb`).
- `dmesg` output if you can get it, especially around display, audio, or SD errors.
- Whether you replaced the U-Boot DTB.

### Contributing

- Read [AGENTS.md](AGENTS.md) before changing the DTS or scripts.
- Use conventional commits: `type(scope): imperative summary`, under 72 characters.
- One hardware fix per commit. Every commit must pass `make check`.
- Test the official patcher on a copy before proposing changes to its anchors (`make patcher-dryrun`).
- Write code, comments, docs, and commit messages in English.
- `archive/` is reference-only. Do not edit or delete its files.

### Credits

This project stands on the work of the R36S, ArkOS, dArkOSen, and ROCKNIX communities:

- Hardkernel and Rockchip for the vendor RK3326 device trees and the ODROID-GO3 joypad driver.
- `djparentx/rg351-kernel-dArkOSen` for the pinned vendor kernel tree.
- dArkOSen and dArkOS RE for the CFW integration and hardware detection contracts.
- ArkOS and ROCKNIX for the panel, LED, and handheld conventions.
- `icefirex/nixos-r36s` for the NV3051D "Panel 4" reference timing.
- The testers and maintainers who reported board variants, cold-boot results, and audio findings.

### License

The board device tree is dual-licensed under **GPL-2.0-or-later OR MIT**, as declared in its SPDX header:

```text
SPDX-License-Identifier: (GPL-2.0+ OR MIT)
```

Vendor DTSI files under `src/vendor/` retain their upstream licenses. This is an unofficial community project with no warranty; you are responsible for backing up your device.

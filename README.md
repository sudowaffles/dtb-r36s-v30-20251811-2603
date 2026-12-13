# R36S V30 Device Tree

A custom device tree (DTB) for the **R36S V30 (2025-11-18, PCB lot 2603)**. It brings back the stock 60 Hz screen timing, the speaker amplifier, and 3.3 V SD-card startup for the vendor Rockchip 4.4 kernel used by dArkOSen and dArkOS RE.

<img src="docs/images/board-v30-20251118-2603.jpeg" width="360" alt="R36S V30 board, PCB lot 2603, top view">

*Board top side. The `R36S-V30 2025-11-18` silkscreen is how you confirm the lot before flashing anything.*

![Board](https://img.shields.io/badge/board-R36S%20V30%20%C2%B7%20lot%202603-blue)
![Panel](https://img.shields.io/badge/panel-NV3051D%20640%C3%97480-informational)
![Kernel](https://img.shields.io/badge/kernel-4.4.189%20vendor-orange)
![License](https://img.shields.io/badge/license-GPL--2.0%2B%20OR%20MIT-green)

> [!IMPORTANT]
> This DTB is made for **one board revision**. It is not a universal R36S file. Please read [Hardware compatibility](#hardware-compatibility) before you copy anything to your SD card.

## What is a DTB?

A DTB is a small file that tells Linux how the hardware is wired: which screen is fitted, which GPIO pins do what, and which power rails to turn on. If the file does not match the board, the screen can stay black or the sound can stop working.

## The files

| File | Needed? | What it is | Name on the card | MD5 |
|---|---|---|---|---|
| [`rk3326-r36s-linux.dtb`](https://github.com/sudowaffles/dtb-r36s-v30-20251811/releases/download/v1.0/rk3326-r36s-linux.dtb) | Yes | Kernel DTB: screen, sound, SD, battery | `rk3326-r36s-linux.dtb` | `c2413bf62ee5994c6acc16451f279b70` |
| [`rg351mp-uboot.dtb`](https://github.com/sudowaffles/dtb-r36s-v30-20251811/releases/download/v1.0/rg351mp-uboot.dtb) | Yes | U-Boot DTB: boot logo timing | `rg351mp-uboot.dtb` | `37f12e8af0c3648ea6133d1601d53875` |
| [`boot.ini`](https://github.com/sudowaffles/dtb-r36s-v30-20251811/releases/download/v1.0/boot.ini) | Yes, for dArkOSen | Tells U-Boot which DTB to load | `boot.ini` | `a5c0969f8715444c2849657e75537c84` |

Download the three files from the [v1.0 release](https://github.com/sudowaffles/dtb-r36s-v30-20251811/releases/tag/v1.0). The MD5 above must match what you downloaded.

Copy all three files into `BOOT`. The reference `boot.ini` already loads `rk3326-r36s-linux.dtb`:

```text
load mmc 1:1 ${dtb_loadaddr} rk3326-r36s-linux.dtb
```

Keep that name the same as the kernel DTB you install. `make bootini-check` checks it for you.

> [!NOTE]
> `boot/boot.ini` is the dArkOSen reference (`root=/dev/mmcblk0p2`). If your image uses a different `root=`, keep your own `boot.ini` instead.

The release files already use the final names, so nothing needs to be renamed. If you build from source, `make dtb` produces the kernel DTB and `scripts/uboot-60hz.sh` produces `build/rg351mp-uboot.dtb`.

QA signed off build `70cb8885`. The current build is `c2413bf6`; the only difference is the LED label (`blue` → `green`), which has no run-time consumer. All build and patcher checks pass. dArkOS RE uses the same kernel, but run-time testing on RE is still pending.

## Hardware compatibility

| Item | Value |
|---|---|
| Model | R36S V30, `2025-11-18`, PCB lot `2603` |
| SoC | Rockchip RK3326 (4× Cortex-A35, Mali-G31 MP2) |
| Power chip | RK817 |
| Screen | NV3051D, 640×480, 4-lane DSI, 29 MHz |
| Storage | SD card only (no eMMC, no SPI NOR) |
| Kernel | Vendor Rockchip 4.4.189 |

### How to check your board

| Check | How | Expected |
|---|---|---|
| Model string | `cat /proc/device-tree/model` | `R36S-V30 2025-11-18 2603` |
| Compatible string | `cat /proc/device-tree/compatible` | `rockchip,rk3326-r36s-linux` |
| Untouched stock DTB | `md5sum /boot/rk3326-r36s-linux.dtb` | `a5e03533b03de7206364f8339581b4b1` |
| Board label | Open the shell and read the PCB | V30 revision, lot `2603` |
| Stock folder | `dtb/r36s/R36S-V30 2025-18-11 2603/` | Present on the stock card |

The stock folder uses the vendor's day/month order (`18-11`). The model string uses year/month/day (`2025-11-18`). Both mean the same board.

**Not supported:** R36S V12, V21, V22, R36S Plus, other 2024–2025 lots, clones such as G80C, and units with a different screen. Do not use this DTB as a drop-in replacement for those boards.

> [!WARNING]
> If you copy this DTB to a different revision, lot, clone, or screen, you may get a **black screen and no boot** until you restore a backup. Back up first, and keep a copy of the original file off the SD card.

## What this fixes

Some V30 cards shipped with an older 78 Hz DTB that had several problems. This DTB is built from source, not patched from that file.

| Area | Older 78 Hz DTB | This DTB |
|---|---|---|
| Screen | 58 MHz, 78 Hz, RG351MP timing | 29 MHz, 59.94 Hz (60 Hz), stock V30 timing |
| Sound | Routing errors, amplifier not enabled | Routing removed, `use-ext-amplifier` |
| SD power | `vcc_sd` capped at 3.0 V, no U-Boot mode | 1.8–3.3 V with `uboot_mode` |
| Battery cutoff | 3000 mV | 3300 mV |
| Power LED | Fake heartbeat on GPIO17 | GPIO77 bicolor, no fake heartbeat |
| Identity | Mixed relabel | Stock model string, empty `bootargs` |

### What that means for you

- **Screen:** the panel runs at the stock 60 Hz timing. With the matching U-Boot DTB, the logo and Linux use the same mode, so there is no visible switch when Linux starts. The final DTB passed 10/10 cold boots (13/13 before the audio change).
- **Sound:** the vendor sound chip cannot use `simple-audio-card,routing`, so that line is removed and the stock amplifier path is used. A 440 Hz stereo test was clean on both channels. GPIO116 is left alone on purpose; driving it high mutes the speaker.
- **SD cards:** the older DTB removed the U-Boot voltage mode and limited card power to 3.0 V. This DTB brings back the stock 1.8 V → 3.3 V startup and 3.3 V card power. At run time the card uses the fast SDR104 mode at 1.8 V.
- **Battery:** the shutdown point is back at 3300 mV instead of 3000 mV, with the stock 3380 mAh design capacity. This is a safer cutoff, not a fix for the battery percentage (see [Known limitations](#known-limitations)).
- **LED:** the power LED is GPIO77. Userspace sets `1` for red and `0` for green; the default is green. The old fake heartbeat on GPIO17 is gone. The red charge LED is controlled by hardware and has no GPIO or DTB entry.
- **Compatibility:** the model string matches the stock V30 file, `bootargs` stays empty, and the seven anchors used by `dArkOSen_dtb_patcher_v1.2.sh` are intact (`make patcher-dryrun` passes).
- **Controls:** QA checked all 17 gamepad buttons, both sticks, both volume keys, and the power key.

## Install

> [!CAUTION]
> Back up all three original files before you copy anything:
>
> - `rk3326-r36s-linux.dtb` — kernel DTB
> - `rg351mp-uboot.dtb` — U-Boot DTB (boot logo)
> - `boot.ini` — U-Boot boot config
>
> Save each one as `.bak`, and keep a copy on your computer or phone. If the new files fail, these backups are your way back.

The normal path only needs a file manager. The `BOOT` partition is FAT32, so Windows, macOS, Linux, and Android can all write to it.

### Step 1 — Back up all three files

Do this first. It is the same on every operating system.

1. Power the console off completely. Hold the power button until it shuts down.
2. Put the SD card in your computer or phone.
3. Open the `BOOT` partition.
4. Copy `rk3326-r36s-linux.dtb`, then rename the copy to `rk3326-r36s-linux.dtb.bak`.
5. Copy `rg351mp-uboot.dtb`, then rename the copy to `rg351mp-uboot.dtb.bak`.
6. Copy `boot.ini`, then rename the copy to `boot.ini.bak`.
7. Copy all three `.bak` files to your computer or phone.

**Don't eject. Continue to Step 2.**

> [!NOTE]
> Copy, don't move. Keep the originals in `BOOT` until the new files are ready.

If your computer hides file extensions, turn them on first. On Windows: **View → Show → File name extensions**.

### Step 2 — Copy the three new files

The card is still connected. Copy these into `BOOT` and replace the old files:

- `rk3326-r36s-linux.dtb`
- `rg351mp-uboot.dtb`
- `boot.ini`

#### Windows, macOS, or Android

1. Open the `BOOT` partition in your file manager.
2. Copy the three files into `BOOT` and replace the old ones.
3. Eject the card safely.
4. Put the card back in the console.

| Platform | Extra step |
|---|---|
| Windows | Turn on file name extensions. If Windows asks to format the Linux `ROOTFS` partition, click **Cancel**. |
| macOS | Eject `BOOT` from Finder before removing the card. |
| Android | Use a USB-C OTG card reader. Choose **File transfer / MTP**, then eject the drive in **Settings → Storage**. |

#### Linux

With a file manager, use the same steps as above.

With a terminal, back up and copy everything in one mount:

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT
sudo mkdir -p /mnt/r36s-boot
sudo mount /dev/disk/by-label/BOOT /mnt/r36s-boot

# Back up the three original files
sudo cp -v /mnt/r36s-boot/rk3326-r36s-linux.dtb \
           /mnt/r36s-boot/rk3326-r36s-linux.dtb.bak
sudo cp -v /mnt/r36s-boot/rg351mp-uboot.dtb \
           /mnt/r36s-boot/rg351mp-uboot.dtb.bak
sudo cp -v /mnt/r36s-boot/boot.ini /mnt/r36s-boot/boot.ini.bak

# Copy the three new files (adjust these paths for your download)
sudo cp -v rk3326-r36s-linux.dtb /mnt/r36s-boot/
sudo cp -v rg351mp-uboot.dtb /mnt/r36s-boot/
sudo cp -v boot.ini /mnt/r36s-boot/boot.ini

sync
sudo umount /mnt/r36s-boot
```

From this repository, the three files are `build/rk3326-r36s-linux.dtb`, `build/rg351mp-uboot.dtb`, and `boot/boot.ini`.

If `by-label/BOOT` is ambiguous, use the device name from `lsblk` (for example `/dev/sdb1`).

### Step 3 — Check the names

- The kernel DTB must stay `rk3326-r36s-linux.dtb`.
- The U-Boot DTB must stay `rg351mp-uboot.dtb`.
- `boot.ini` must load the kernel DTB by the same name:

```text
load mmc 1:1 ${dtb_loadaddr} rk3326-r36s-linux.dtb
```

If you renamed the kernel DTB, edit that line in `boot.ini` to match, or rename the file back. `make bootini-check` verifies the pair.

> [!WARNING]
> `boot.ini` is set up for dArkOSen (`root=/dev/mmcblk0p2`). If your image uses a different `root=`, keep your own `boot.ini` instead of the reference file.
>
> If the console will not boot after replacing the U-Boot DTB or `boot.ini`, restore `rg351mp-uboot.dtb.bak` and `boot.ini.bak` from Step 1.

### Step 4 — Boot and check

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

If the console will not boot, see [Troubleshooting and recovery](#troubleshooting-and-recovery).

## Known limitations

These are limits of the board or the vendor kernel. Editing the DTB will not fix them.

| Area | What you will see | What to do |
|---|---|---|
| Headphone detect | The jack still mutes the speaker, but the OS cannot tell when you plug in. | Keep `hp-det-gpio` as-is. Do not invent a new pin. |
| `SPK_HP` path | The software always reports the combined speaker/headphone path. The jack's mechanical switch picks the real output. | Nothing. This is normal. |
| Battery percentage | It jumps around (for example 59 → 100 → 62 %) and `charge_counter` is always 0. | Use dArkOSen's Battery Calibration Tool. The DTB cannot fix it. |
| CPU speed | dArkOSen's `darkosen-oc` limits the CPU to 1296 MHz. | The DTB does not raise the limit. The official patcher may raise the voltage ceiling to 1.4 V for overclocking. |
| OTG | The OTG port works as a USB host for flash drives. USB gadget mode did not work. | Use the dArkOSen `wifi_disable.sh` / `toggle_wifi.sh` switch. |
| `OTG_fix.sh` | Its `vcc_host`/GPIO15 and `rumble-gpio`/GPIO0 changes caused a boot failure on this V30. | Do not apply it. |
| `vcc_ddr` readback | It reports 500 mV. | This is a normal DCDC3 feedback artifact. Do not "fix" it. |
| Charging LEDs | The red charge LED is hardware-driven. If the power LED is red too, both look red and the indicator is brighter. | Expected. There is no software control for the charge LED. |
| Storage | SD card only. | There is no eMMC or SPI NOR. |
| Rumble | The API exists, but the motor is not fitted on this unit. | Do not expect haptics. |
| 78 Hz | Not provided. | 60 Hz is the tested default. 78 Hz would need its own testing. |
| dArkOS RE | The DTB is built for the same kernel, but RE testing is still pending. | Treat RE as "should work", not "fully tested". |

## Troubleshooting and recovery

| Problem | First thing to try |
|---|---|
| Black screen after boot | Wait 30 seconds. If nothing, charge for 30 minutes and retry. Then restore `rk3326-r36s-linux.dtb.bak`. |
| Black screen after a U-Boot or `boot.ini` change | Restore `rg351mp-uboot.dtb.bak` and `boot.ini.bak`. |
| Boot stops at U-Boot | The name in `boot.ini` does not match the file. Keep the DTB named `rk3326-r36s-linux.dtb`, or fix the line. |
| No sound | Raise the volume, plug and unplug headphones, reboot. Do not add `spk-ctl-gpios`. |
| Headphones do not switch in the UI | Known limitation. The jack still mutes the speaker by itself. |
| Battery percentage jumps | Known kernel limitation. Use the dArkOSen calibration tool. |
| Wi-Fi gone after an OTG test | Run `sudo /usr/local/bin/wifi_enable.sh` or reboot. Do not apply `OTG_fix.sh`. |
| Windows asks to format a partition | Click Cancel. It is the Linux `ROOTFS` partition. |

### Restore your backup

1. Power off and put the SD card in your computer.
2. Open `BOOT`.
3. Delete or rename the new `rk3326-r36s-linux.dtb`.
4. Rename `rk3326-r36s-linux.dtb.bak` back to `rk3326-r36s-linux.dtb`.
5. If needed, rename `rg351mp-uboot.dtb.bak` back to `rg351mp-uboot.dtb`.
6. If needed, rename `boot.ini.bak` back to `boot.ini`.
7. Eject, then boot.

### If you have no backup

The stock card may still contain the original files at:

```text
dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb
dtb/r36s/R36S-V30 2025-18-11 2603/rg351mp-uboot.dtb
dtb/r36s/R36S-V30 2025-18-11 2603/boot.ini
```

The kernel MD5 should be `a5e03533…`. Copy the files to `BOOT` with the same names, then boot.

> [!CAUTION]
> If the console does not respond at all, do not keep trying random DTBs from other R36S variants. Re-flash the CFW image instead, then restore your settings.

More detail: [docs/troubleshooting.md](docs/troubleshooting.md).

## Build from source

You do not need a cross-compiler. `cpp` expands the source and `dtc` builds the DTB.

Prerequisites: `make`, `cpp`, `dtc` (tested with 1.7.2), and `curl` if you need to fetch the vendor files.

```bash
# Debian / Ubuntu
sudo apt install device-tree-compiler make curl

# Fetch the pinned vendor files (only needed once)
bash scripts/fetch-vendor.sh

# Build and check
make dtb
make check

# Optional checks
make diff REF="/boot/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb"
make patcher-dryrun
make bootini-check
```

`make patcher-dryrun` runs the official patcher on a temporary copy, so `/boot` is never touched. `make install` runs the `boot.ini` check before it writes anything. It is a dry run unless you add `CONFIRM=yes`.

There is no `make vendor` target. Use `bash scripts/fetch-vendor.sh`, which reads the pinned commit in `vendor.lock`.

Project layout:

```text
src/          board DTS + pinned vendor DTSI
boot/         reference boot.ini (DTB file-name contract)
build/        generated DTBs and preprocessed DTS (not committed)
scripts/      fetch, check, diff, patcher dry-run, install, runtime checks
docs/         English hardware, QA, and build documentation
docs/images/  board photos
archive/docs/ legacy Indonesian audit docs (read-only)
LICENSE       GPL-2.0 text
vendor.lock   pinned vendor commit and file list
```

Full details: [docs/building.md](docs/building.md).

## Community

### Reporting an issue

Please include:

- The exact model string from `cat /proc/device-tree/model`.
- A photo or text of the board label (revision and lot).
- CFW name and version, plus `uname -r`.
- SD card brand and model.
- The DTB MD5 you are running (`md5sum /boot/rk3326-r36s-linux.dtb`).
- `dmesg` output if you can get it, especially around screen, sound, or SD errors.
- Whether you replaced the U-Boot DTB.

### Contributing

- Read [AGENTS.md](AGENTS.md) before changing the DTS or scripts.
- Use conventional commits: `type(scope): imperative summary`, under 72 characters.
- One hardware fix per commit. Every commit must pass `make check`.
- Test the official patcher on a copy before changing its anchors (`make patcher-dryrun`).
- Write code, comments, docs, and commit messages in English.
- `archive/docs/` is reference-only. Do not edit or delete it.

### Credits

This project builds on the work of the R36S, ArkOS, dArkOSen, and ROCKNIX communities:

- [lcdyk0517/arkos4clone](https://github.com/lcdyk0517/arkos4clone) — the initial DTB and ArkOS/dArkOS porting reference for this project.
- Hardkernel and Rockchip for the vendor RK3326 device trees and the ODROID-GO3 joypad driver.
- [djparentx/rg351-kernel-dArkOSen](https://github.com/djparentx/rg351-kernel-dArkOSen) for the pinned vendor kernel tree.
- [djparentx/dArkOSen-R36S](https://github.com/djparentx/dArkOSen-R36S) and [southoz/dArkOSRE-R36](https://github.com/southoz/dArkOSRE-R36) for the CFW integration and hardware detection.
- [ArkOS](https://github.com/christianhaitian/arkos) and [ROCKNIX](https://github.com/ROCKNIX/distribution) for the panel, LED, and handheld conventions.
- [icefirex/nixos-r36s](https://github.com/icefirex/nixos-r36s) for the NV3051D "Panel 4" reference timing.
- The testers and maintainers who reported board variants, cold-boot results, and audio findings.

### License

The board device tree is dual-licensed under **GPL-2.0-or-later OR MIT**, as declared in its SPDX header:

```text
SPDX-License-Identifier: (GPL-2.0+ OR MIT)
```

The repository also ships the full GPL-2.0 text in [LICENSE](LICENSE).

Vendor DTSI files under `src/vendor/` keep their upstream licenses. This is an unofficial community project with no warranty. Back up your device before testing.

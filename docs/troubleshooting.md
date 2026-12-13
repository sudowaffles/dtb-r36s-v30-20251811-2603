# Troubleshooting & Recovery

This page covers the problems people actually hit after replacing the R36S V30 DTB. Start with [Restore your backup](#restore-your-backup) if the console does not boot; almost every display problem is solved by putting the original file back.

Board covered: R36S V30, 2025-11-18, PCB lot 2603.

## First: is it the DTB?

| Observation | Likely cause |
|---|---|
| Screen stays black, backlight off, no logo | Wrong panel timing, missing DTB, or wrong `boot.ini` name |
| Logo appears, then black before the OS | Kernel DTB/panel mismatch, or kernel did not load |
| Logo appears at 78 Hz, then switches | Kernel DTB replaced, U-Boot DTB still on 78 Hz (harmless) |
| OS boots but colours are wrong or image is shifted | Different panel variant |
| OS boots but there is no sound | Audio routing, mixer, or jack state |
| Device does not power on at all | Battery, charger, or card — not the DTB |

If you changed the U-Boot DTB or `boot.ini`, restore them too before debugging further.

## Restore your backup

You need a computer or phone that can write to the FAT32 `BOOT` partition.

1. Power the console off completely.
2. Remove the SD card and open `BOOT`.
3. Rename or delete `rk3326-r36s-linux.dtb`.
4. Rename `rk3326-r36s-linux.dtb.bak` to `rk3326-r36s-linux.dtb`.
5. If you changed it, rename `rg351mp-uboot.dtb.bak` to `rg351mp-uboot.dtb`.
6. If you changed it, rename `boot.ini.bak` to `boot.ini`.
7. Eject safely, insert the card, and power on.

Verify the restored file:

```bash
md5sum /boot/rk3326-r36s-linux.dtb
# stock V30: a5e03533b03de7206364f8339581b4b1
```

### No backup on the card

The stock card may still contain the original files:

```text
BOOT/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb
BOOT/dtb/r36s/R36S-V30 2025-18-11 2603/rg351mp-uboot.dtb
BOOT/dtb/r36s/R36S-V30 2025-18-11 2603/boot.ini
```

Copy them to the root of `BOOT` with the same names. The kernel MD5 should be `a5e03533…`.

If that folder is not present and you have no copy anywhere, re-flash the CFW image. Do not keep trying DTBs from other R36S revisions.

> [!CAUTION]
> A bad U-Boot DTB or `boot.ini` can stop the console before Linux starts. If the screen never shows a logo, restore `rg351mp-uboot.dtb.bak` and `boot.ini.bak` first.

## Black screen after boot

Work through these in order:

1. **Wait 30 seconds.** First boot after a DTB change can take longer than usual.
2. **Charge for 30 minutes.** A low battery can look like a dead device. Use a known-good charger and cable.
3. **Check the file name.** The card must contain `rk3326-r36s-linux.dtb`, spelled exactly, in the root of `BOOT`.
4. **Check that you copied the kernel DTB.** If you copied the U-Boot DTB over the kernel name, the kernel cannot use it.
5. **Restore the backup.** If the stock DTB also gives a black screen, the problem is the card image or the hardware, not this DTB.
6. **Check the panel.** This DTB is for NV3051D. A different panel needs a different timing.

### Backlight is on but the image is black

That usually means the panel is powered but the DSI timing or init sequence does not match. Restore the backup; do not edit the init sequence by hand.

### Image is shifted, torn, or the wrong colour

Also a panel mismatch. The 29 MHz timing is specific to the NV3051D used on this lot. Restore the backup.

## Boot stops at U-Boot

`boot.ini` loads the kernel DTB by exact file name:

```text
load mmc 1:1 ${dtb_loadaddr} rk3326-r36s-linux.dtb
```

If that file is missing, U-Boot stops. If the line names a different file, U-Boot boots that file.

Fix it one of two ways:

- Rename your DTB to `rk3326-r36s-linux.dtb`, or
- Edit the one `load mmc … ${dtb_loadaddr} …` line so the name matches the file on the card.

Then verify from a checkout of this repository on the device:

```bash
make bootini-check
```

`make bootini-check` must report `ok` for both the file and the load line. `make install` also runs this preflight before writing anything.

> [!NOTE]
> `rg351mp-uboot.dtb` is not referenced in `boot.ini`. Do not "fix" it by adding a line there.

## No sound

The speaker amplifier is enabled by the DTB with `use-ext-amplifier`. GPIO116 is deliberately unclaimed and must stay that way.

1. Raise the volume with the volume keys.
2. Open the audio mixer and confirm the output is not muted.
3. Plug in headphones and remove them; the jack switch may be between states.
4. Reboot once.
5. Check for routing errors:

   ```bash
   sudo dmesg | grep -i 'Failed to add route'
   ```

   This should print nothing with the correct DTB.

6. Confirm the card and codec exist:

   ```bash
   aplay -l
   ```

> [!WARNING]
> Do not add `spk-ctl-gpios` to the DTB. Driving GPIO116 high mutes the speaker amplifier. Do not copy audio nodes from other R36S variants.

### Headphones do not switch in the UI

Known limitation. This board has no GPIO jack-detect signal; GPIO86 never changes and no `EV_SW` event is emitted. The jack still mutes the speaker mechanically, so audio works, but the OS cannot react to the plug. There is no DTB fix.

## Battery percentage jumps

Known vendor-kernel behaviour, not a DTB defect:

- Capacity is a linear map of voltage from 3300 mV (0 %) to 3900 mV (100 %).
- Charging raises the voltage, so the reading can hit 100 % early and drop when you unplug.
- `charge_counter` is always 0 and `CURRENT_NOW` can look implausible.

What to do:

- Keep the 3300 mV shutdown threshold. Do not lower it.
- Use dArkOSen's Battery Calibration Tool if you want a better userspace reading.
- Do not edit `ocv_table` or `power_off_thresd` to chase the percentage.

See [battery-gauge.md](battery-gauge.md).

## Charging and LEDs

| Symptom | Explanation |
|---|---|
| Two red LEDs while charging | The power LED is red and the separate charge LED is hardware-driven; both light. |
| Charge LED stays on | It is wired to the charger, not to software. |
| Power LED is green | Default. Userspace sets GPIO77 low at boot. |
| Power LED does not change colour | Use `/usr/local/bin/Change LED to Red.sh` or `Change LED to Green.sh`. |
| `batt_led` errors in logs | Userspace LED services can race; they are not DTB errors. |

Charging detection itself is reliable: `ac/online` changes on plug and unplug.

## Wi-Fi and OTG

- Wi-Fi is a USB RTL8188ETV module. If it disappears after an OTG experiment, run:

  ```bash
  sudo /usr/local/bin/wifi_enable.sh
  ```

  or reboot.

- The OTG port works as a USB host for flash drives.
- USB gadget mode did not enumerate on this unit.
- Use `wifi_disable.sh` / `toggle_wifi.sh` to switch the port.

> [!CAUTION]
> Do **not** apply `/opt/system/Advanced/OTG_fix.sh` on this V30. Its `vcc_host`/GPIO15 and `rumble-gpio`/GPIO0 changes caused a boot failure. The validated DTB does not need it.

## SD card not detected

1. Reseat the card and check the card detect pin (GPIO3).
2. Try a different card. The validated unit used a SanDisk 64 GB card at SDR104.
3. Check the kernel log:

   ```bash
   sudo dmesg | grep -Ei 'mmc0|dwmmc|sdhci'
   ```

4. If the card works in a PC but not the console, the card may not support the 1.8 V signal mode. The U-Boot 3.3 V init in this DTB helps with cards that need a higher initial voltage, but it cannot fix a failing card.

## After a CFW update

A CFW update can overwrite `/boot/rk3326-r36s-linux.dtb` and `/boot/boot.ini`.

1. Check the model string and DTB MD5 after every update.
2. Reinstall the DTB if needed.
3. Keep the file name `rk3326-r36s-linux.dtb`.
4. Re-run `make bootini-check` if you have the repository on the device.

The official `dArkOSen_dtb_patcher_v1.2.sh` rewrites `/boot/*linux.dtb` in place. Its anchors are documented in the [README](../README.md#building-from-source). Test it on a copy first (`make patcher-dryrun`).

## Windows, Linux, and Android file-transfer issues

| Problem | Fix |
|---|---|
| Windows says "You need to format the disk" | It is the Linux `ROOTFS` partition. Click **Cancel**. |
| The file is named `.dtb.bak.dtb` | Turn on file name extensions before renaming. |
| The new DTB is not visible | Check you are in the `BOOT` partition, not `EASYROMS`. |
| Android cannot write to the card | Eject and reconnect; choose **File transfer / MTP**; try Material Files or Solid Explorer. |
| Linux mount fails | Use `lsblk` to find the FAT32 partition, then mount it by device name. |
| Changes disappear after unplug | Run `sync` before unmounting, or use **Eject** in the file manager. |

## What to include in a bug report

- Model string from `/proc/device-tree/model`.
- Board revision and lot from the PCB.
- CFW name/version and `uname -r`.
- DTB MD5 (`md5sum /boot/rk3326-r36s-linux.dtb`).
- SD card brand/model.
- Whether you replaced the U-Boot DTB.
- `sudo dmesg` output around the failure.
- A clear description of what you see: no backlight, logo only, wrong colours, and so on.

Do not attach a DTB you edited by hand unless you also attach the source change. Decompiled-and-recompiled DTBs break phandles and are hard to review.

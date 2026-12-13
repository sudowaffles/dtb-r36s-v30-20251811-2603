# Validation 2026-12-12

Board: R36S V30, 2025-11-18, PCB lot 2603
Kernel: 4.4.189 vendor
DTB: `/boot/rk3326-r36s-linux.dtb`, md5 `70cb88853ab51e64d95e7fa64aee066f`
Build source: `src/rk3326-r36s-v30-2603.dts`

Revision note: the pre-audio DTB `1a68a23a` passed 13/13 cold boots and 3/3
suspend cycles. The final audio DTB `70cb8885` passed 10/10 cold boots and 3/3
suspend cycles; the audio fix changes only the codec node.

## Boot and display

- `[verified]` Boot succeeds; model reports `R36S-V30 2025-11-18 2603`.
- `[verified]` DRM mode `640x480p60`, `clk[29000] real_clk[29000]`.
- `[verified]` Timing `H: 640 686 688 732`, `V: 480 645 647 661`.
- `[verified]` DSI link `192 x 4 Mbps`.
- `[verified]` No DSI underflow in the current boot.
- `[verified]` DSI deferred probe (`-517`) recovered and bound.

## U-Boot DTB

- `[verified]` `/boot/rg351mp-uboot.dtb` md5
  `37f12e8af0c3648ea6133d1601d53875`.
- `[verified]` U-Boot panel timing is now 29 MHz, 46/2/44, 165/2/14,
  `pixelclk-active=1`, matching the kernel DTB.
- `[verified]` Only the seven timing properties changed; init sequence,
  phandles, backlight, and regulators are unchanged.
- `[verified]` Boot after installing the U-Boot DTB succeeded; cold-boot entry
  13 reported `640x480p60`, SD SDR104, and no filtered errors.
- `[verified]` Final DTB `70cb8885` + U-Boot `37f12e8a`: 10/10 cold boots; the
  60 Hz logo was visually confirmed.
- `[verified]` Visual confirmation: the U-Boot logo runs at 60 Hz without a
  mode switch.

## boot.ini

- `[verified]` `/boot/boot.ini` md5 `c54fdc8334d648ca18b976f5351ce317`
  loads `rk3326-r36s-linux.dtb` (line 13), the installed kernel DTB.
- `[verified]` `make bootini-check` passes: exactly one DTB load line, the name
  matches, and the file exists in `/boot`.
- `[verified]` `make install` runs the same preflight and aborts on a name
  mismatch; `FORCE=yes` skips it.
- `[verified]` Reference copy `boot/boot.ini` md5
  `a5c0969f8715444c2849657e75537c84`; it differs from the installed file only by
  the warning comment header.
- `[verified]` Simulated mismatch (`rk3326-rg351mp-linux.dtb`) and a missing DTB
  file are both rejected with a non-zero exit.

## GPIO

- `[verified]` GPIO77 is owned by sysfs (userspace bicolor LED).
- `[verified]` GPIO112 is owned by `reset-gpios` (panel reset).
- `[corrected]` GPIO116 is **unclaimed by design**; it does not appear in
  `debugfs` and must stay that way. See the correction note at the end of this
  document.
- `[verified]` GPIO17 is no longer claimed by a heartbeat LED.
- `[verified]` GPIO86 is owned by headphone detection, input high.
- `[verified]` GPIO3 is SD card detect, GPIO11 is DC detect.

## Regulators

- `[verified]` `vccio_sd` 1800 mV, `vcc_sd` 3300 mV.
- `[verified]` `vcc_wifi` 3300 mV, present and enabled.
- `[verified]` `vcc_lcd` 2800 mV, `vcc_backlight` 3300 mV.
- `[verified]` `vdd_arm` 1350 mV, `vdd_logic` 1025 mV.
- `[verified]` `vcc_ddr` still reads 500 mV; expected DCDC3 feedback-mode artifact.

## SD and storage

- `[verified]` `mmc0` runs at 150 MHz, 4-bit, SDR104, 1.8 V signal.
- `[verified]` No eMMC or SPI NOR.

## Audio

- `[verified]` No `Failed to add route` messages.
- `[verified]` The stock-like path (`use-ext-amplifier`, `spk-mute-delay-ms=50`,
  `volume-min-db=32`) drives the speaker.
- `[verified]` Audible 440 Hz stereo test at volume 200; both channels played.
- `[verified]` GPIO116 must stay unclaimed; forcing it high with
  `spk-ctl-gpios` mutes the speaker.
- `[verified]` `hp-ctl` is still absent; headphone detect remains non-functional
  as before.

## LED

- `[verified]` GPIO77 is the bicolor LED: high = red, low = green.
- `[verified]` Observed red -> green -> red -> green -> red with
  `batt_led.service` stopped.
- `[verified]` `batt_led.service` restores red above 20% battery (93% during
  the test).

## Input

- `[verified]` `GO-Super Gamepad` (`event2`): A/B/X/Y
  (BTN_SOUTH/EAST/NORTH/WEST), D-pad four directions, L1/R1/L2/R2
  (BTN_TL/TR/TL2/TR2), five BTN_TRIGGER_HAPPY buttons
  (Start/Select/Function/Thumbs), and ABS_X/Y/RX/RY for both sticks.
- `[verified]` `odroidgo3-keys` (`event3`): KEY_VOLUMEUP and KEY_VOLUMEDOWN.
- `[verified]` Force-feedback capabilities are present (FF_RUMBLE, FF_PERIODIC,
  FF_SQUARE, FF_TRIANGLE, FF_SINE, FF_GAIN).
- `[n/a]` Rumble motor is not populated on this unit; the FF capabilities stay
  in the DTB for other users.
- `[pending]` Map the five BTN_TRIGGER_HAPPY codes to physical labels.

## Power, CPU, thermal, wireless

- `[verified]` Charger detect: unplug -> `ac=0`, `Discharging`, current about
  -0.59 A, DC detect low; plug -> `ac=1`, `Charging`, current about +1.05 A,
  DC detect high.
- `[note]` Capacity jumps 94% -> 47% on unplug and 47% -> 97% on plug. Root
  cause is the vendor `rk817_battery.c` RG351P voltage hack, not the DTB; see
  `docs/battery-gauge.md`.
- `[out of scope]` This DTB project does not modify `batteryplus`, the LED
  scripts, or the kernel. Native sysfs capacity still jumps; calibration and
  any driver patch are dArkOSen-specific work outside this repository.
- `[verified]` CPU policy max is 1296 MHz.
- `[verified]` Thermal zones report about 65 C.
- `[verified]` Battery reports 3380 mAh design capacity and health good.
- `[verified]` RTL8188ETV USB WiFi is connected to the AP.
- `[verified]` GPU probed as `mali0`, current frequency 400 MHz.

## Suspend/resume

- `[verified]` Suspend reaches `Suspended for 4.315 seconds`.
- `[verified]` `suspend of devices complete` in 205 ms; `resume of devices
  complete` in 412 ms.
- `[verified]` DSI re-links at `192 x 4 Mbps` after resume.
- `[verified]` SD re-initializes from 400 kHz to 150 MHz SDR104.
- `[verified]` Display remains `640x480p60` after resume.
- `[verified]` WiFi reconnects after the USB controller re-enumerates.
- `[inference]` Wake source was the power key, pressed by the operator. This
  kernel lacks `/sys/power/suspend_stats`, so the wake source was not read from
  sysfs.
- `[note]` The suspend test produced two `PM: suspend entry` lines; the first
  request was superseded by the systemd unit request, and the second completed
  the real suspend/resume cycle.
- `[verified]` Pre-audio DTB `1a68a23a`: 3-cycle RTC-wake matrix passed;
  suspended for 3.962 s, 4.175 s, and 4.408 s; resume took about 409 ms each
  cycle. `rtcwake` used `/dev/rtc0` (`rk808-rtc`), so no power-key press was
  needed.
- `[verified]` Final DTB `70cb8885`: 3-cycle RTC-wake matrix passed; suspended
  for 4.778 s, 4.189 s, and 4.607 s; resume took about 409 ms each cycle.

## Cold-boot matrix

- `[verified]` Final DTB `70cb8885` + U-Boot `37f12e8a`: 10/10 cold boots
  passed; this is the final validation matrix.
- `[verified]` Pre-audio DTB `1a68a23a`: 13/13 cold boots passed in the earlier
  run.
- `[verified]` Each boot had a unique `boot_id` and was logged 26-27 s after
  power-on.
- `[verified]` Each boot reported `640x480p60`, `clk[29000]`, SD SDR104 at
  150 MHz, WiFi up, and no filtered errors.
- `[pending]` Optional: continue the final matrix to 30 cycles.

## Stress/thermal

- `[verified]` 2-minute 4-core OpenSSL SHA256 load.
- `[verified]` CPU stayed at 1248-1296 MHz; SoC 76-82 C, GPU 72-78 C.
- `[verified]` DMC scaled 528 <-> 786 (178 transitions each); GPU stayed at
  400 MHz because the load was CPU-only.
- `[verified]` No thermal shutdown or new kernel errors. After stopping the
  load, cooling returned to state 0 and CPU to 1296 MHz.

## USB gadget

- `[verified]` `libcomposite` and `usb_f_mass_storage` modules are available;
  `modprobe libcomposite` creates `/sys/kernel/config/usb_gadget`.
- `[verified]` ConfigFS gadget creation with a `mass_storage.0` function works;
  UDC `ff300000.usb` was left unbound.
- `[verified]` USB host: the A-DATA flash drive enumerated as `sda`/`sda1`,
  mounted read-only, and its files were listed using
  `wifi_disable.sh` -> OTG -> `wifi_enable.sh`.
- `[verified]` WiFi returned after the switch; `wifi_monitor.service` is
  enabled/active and no blacklist leftovers remain.
- `[not validated]` USB gadget mass-storage enumeration: two attempts (plain
  FAT image and MBR+FAT partition) left the UDC `not attached`. The Arch PC
  detected USB but no block device appeared. The OTG port appears host-only
  for data, or the cable/port does not provide device-role CC/ID signaling.
  Host mode works; gadget mode is not validated on this V30.
- `[note]` The gadget wrapper's fallback restored WiFi;
  `wifi_monitor.service` is enabled/active and no blacklist leftovers remain.
- `[note]` The DTB stays at `70cb8885`; no `vcc_host`/rumble change is needed.
- `[note]` Applying the official `OTG_fix.sh` (`vcc_host` on GPIO0_B7,
  `rumble-gpio` on GPIO0_A0, PWM0 disabled) caused a **boot failure** on this
  V30. The validated `70cb8885` DTB was restored. Do not apply that fix
  blindly on this board.

## Known benign warnings

- PVTM `failed to get rst` and GPU/DMC `Failed to get leakage` are normal on
  this SoC.
- `odroidgo3-joypad` floods dmesg with `joypad->level` debug prints; this is a
  driver debug issue, not a DTB issue.
- DMC probes before DFI; `devfreq-event : dfi` is missing.
- `rk-vcodec` lacks `clk_cabac` but initializes.
- `cpu cpu0: failed to find power_model node` also appears on the stock tree.
- `hp-ctl` lookup fails because the board has no headphone control GPIO.

## Pending validation

- Optional: continue final cold-boot matrix to 30/30 (10/10 so far).
- dArkOS RE test.
- Optional 78 Hz panel profile.
- SD card matrix with multiple cards.
- GPU load and long soak.
- `[deferred]` Battery gauge calibration and low-battery behavior (dArkOSen-specific).

## Validation artifacts

- `docs/validation/cold-boot-matrix-2026-12-12.log` (pre-audio 13/13)
- `docs/validation/suspend-matrix-2026-12-12.log` (pre-audio 3/3)
- `docs/validation/cold-boot-matrix-final-2026-12-12.log` (final 10/10)
- `docs/validation/suspend-matrix-final-2026-12-12.log` (final 3/3)
- `docs/validation/otg-host-test-2026-12-12.log` (USB host / flash drive)
- `docs/validation/otg-gadget-test-2026-12-12.log` (USB gadget, plain image)
- `docs/validation/otg-gadget-test-partitioned-2026-12-12.log` (USB gadget, partitioned image)

The raw logs were archived here and removed from `/boot` after validation.

## Corrections

### 2026-12-13: GPIO116 ownership

The GPIO section originally stated:

> `[verified]` GPIO116 is owned by `spk-ctl`, output high (speaker amp enabled).

That was wrong, and it contradicted the Audio section of the same document,
which already said GPIO116 must stay unclaimed. Runtime checks during the
2026-12-13 QA session confirmed:

- `gpio-116` does not appear in `/sys/kernel/debug/gpio` at all.
- The codec logs `rk817-codec: lookup for GPIO spk-ctl failed`, because the DTB
  deliberately has no `spk-ctl-gpios` property.
- The speaker works with the pin unclaimed.

Current wording: GPIO116 is unclaimed by design and must remain so. Driving it
high mutes the speaker amplifier. See `docs/qa-report-r36s-v30.md` (QA-08,
QA-11) for the evidence.

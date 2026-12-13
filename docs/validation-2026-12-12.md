# Validation Report — 2026-12-12

Board: R36S V30, 2025-11-18, PCB lot 2603
Kernel: 4.4.189 vendor
Firmware: dArkOSen
Build source: `src/rk3326-r36s-v30-2603.dts`

## Artifacts tested

| Artifact | MD5 | Notes |
|---|---|---|
| Kernel DTB, pre-audio | `1a68a23a…` | 13/13 cold boots, 3/3 suspend cycles |
| Kernel DTB, final | `70cb88853ab51e64d95e7fa64aee066f` | 10/10 cold boots, 3/3 suspend cycles |
| U-Boot DTB | `37f12e8af0c3648ea6133d1601d53875` | 60 Hz panel timing |
| Installed `boot.ini` | `c54fdc8334d648ca18b976f5351ce317` | loads `rk3326-r36s-linux.dtb` |

The final audio change modifies only the codec node.

## Boot and display

- Boot succeeds; the model reports `R36S-V30 2025-11-18 2603`.
- DRM mode `640x480p60`, `clk[29000] real_clk[29000]`.
- Timing `H: 640 686 688 732`, `V: 480 645 647 661`.
- DSI link `192 x 4 Mbps`.
- No DSI underflow in the current boot.
- DSI deferred probe (`-517`) recovered and bound.

## U-Boot DTB

- `/boot/rg351mp-uboot.dtb` MD5 is `37f12e8af0c3648ea6133d1601d53875`.
- U-Boot panel timing is 29 MHz, 46/2/44, 165/2/14, `pixelclk-active=1`, matching the kernel DTB.
- Only the panel timing properties changed; init sequence, phandles, backlight, and regulators are unchanged.
- Boot after installing the U-Boot DTB succeeded; cold-boot entry 13 reported `640x480p60`, SD SDR104, and no filtered errors.
- Final DTB `70cb8885` + U-Boot `37f12e8a`: 10/10 cold boots; the 60 Hz logo was visually confirmed.
- The U-Boot logo runs at 60 Hz without a mode switch.

## boot.ini

- `/boot/boot.ini` MD5 `c54fdc8334d648ca18b976f5351ce317` loads `rk3326-r36s-linux.dtb` (line 13), the installed kernel DTB.
- `make bootini-check` passes: exactly one DTB load line, the name matches, and the file exists in `/boot`.
- `make install` runs the same preflight and aborts on a name mismatch; `FORCE=yes` skips it.
- Reference copy `boot/boot.ini` MD5 `a5c0969f8715444c2849657e75537c84`; it differs from the installed file only by the warning comment header.
- A simulated mismatch (`rk3326-rg351mp-linux.dtb`) and a missing DTB file are both rejected with a non-zero exit.

## GPIO

- GPIO77 is owned by sysfs (userspace bicolor LED).
- GPIO112 is owned by `reset-gpios` (panel reset).
- GPIO116 is unclaimed by design; it does not appear in `debugfs` and must stay that way.
- GPIO17 is not claimed by a heartbeat LED.
- GPIO86 is owned by headphone detection, input high.
- GPIO3 is SD card detect, GPIO11 is DC detect.

## Regulators

- `vccio_sd` 1800 mV, `vcc_sd` 3300 mV.
- `vcc_wifi` 3300 mV, present and enabled.
- `vcc_lcd` 2800 mV, `vcc_backlight` 3300 mV.
- `vdd_arm` 1350 mV, `vdd_logic` 1025 mV.
- `vcc_ddr` reads 500 mV; expected DCDC3 feedback-mode artifact.

## SD and storage

- `mmc0` runs at 150 MHz, 4-bit, SDR104, 1.8 V signal.
- No eMMC or SPI NOR.

## Audio

- No `Failed to add route` messages.
- The stock-like path (`use-ext-amplifier`, `spk-mute-delay-ms=50`, `volume-min-db=32`) drives the speaker.
- Audible 440 Hz stereo test at volume 200; both channels played.
- GPIO116 must stay unclaimed; forcing it high with `spk-ctl-gpios` mutes the speaker.
- `hp-ctl` is absent; headphone detection remains non-functional.

## LED

- GPIO77 is the bicolor LED: high = red, low = green.
- Red → green → red → green → red was observed with `batt_led.service` stopped.
- `batt_led.service` restores red above 20% battery (93% during the test).

## Input

- `GO-Super Gamepad` (`event2`): A/B/X/Y (BTN_SOUTH/EAST/NORTH/WEST), D-pad four directions, L1/R1/L2/R2 (BTN_TL/TR/TL2/TR2), five BTN_TRIGGER_HAPPY buttons (Start/Select/Function/Thumbs), and ABS_X/Y/RX/RY for both sticks.
- `odroidgo3-keys` (`event3`): KEY_VOLUMEUP and KEY_VOLUMEDOWN.
- Force-feedback capabilities are present (FF_RUMBLE, FF_PERIODIC, FF_SQUARE, FF_TRIANGLE, FF_SINE, FF_GAIN).
- The rumble motor is not populated on this unit; the FF capabilities stay in the DTB for other users.

## Power, CPU, thermal, wireless

- Charger detect: unplug → `ac=0`, `Discharging`, current about −0.59 A, DC detect low; plug → `ac=1`, `Charging`, current about +1.05 A, DC detect high.
- Capacity jumps 94% → 47% on unplug and 47% → 97% on plug. The cause is the vendor `rk817_battery.c` RG351P voltage hack, not the DTB; see [battery-gauge.md](battery-gauge.md).
- The DTB does not modify `batteryplus`, the LED scripts, or the kernel. Native sysfs capacity still jumps; calibration and any driver patch are dArkOSen-specific work outside this repository.
- CPU policy max is 1296 MHz.
- Thermal zones report about 65 °C.
- Battery reports 3380 mAh design capacity and good health.
- RTL8188ETV USB WiFi is connected to the AP.
- GPU probed as `mali0`, current frequency 400 MHz.

## Suspend/resume

- Suspend reaches `Suspended for 4.315 seconds`.
- `suspend of devices complete` in 205 ms; `resume of devices complete` in 412 ms.
- DSI re-links at `192 x 4 Mbps` after resume.
- SD re-initializes from 400 kHz to 150 MHz SDR104.
- Display remains `640x480p60` after resume.
- WiFi reconnects after the USB controller re-enumerates.
- Wake source was the power key, pressed by the operator. This kernel lacks `/sys/power/suspend_stats`, so the wake source was not read from sysfs.
- One test produced two `PM: suspend entry` lines; the first request was superseded by the systemd unit request, and the second completed the suspend/resume cycle.
- Pre-audio DTB `1a68a23a`: 3-cycle RTC-wake matrix passed; suspended for 3.962 s, 4.175 s, and 4.408 s; resume took about 409 ms each cycle. `rtcwake` used `/dev/rtc0` (`rk808-rtc`), so no power-key press was needed.
- Final DTB `70cb8885`: 3-cycle RTC-wake matrix passed; suspended for 4.778 s, 4.189 s, and 4.607 s; resume took about 409 ms each cycle.

## Cold-boot matrix

- Final DTB `70cb8885` + U-Boot `37f12e8a`: 10/10 cold boots passed.
- Pre-audio DTB `1a68a23a`: 13/13 cold boots passed in the earlier run.
- Each boot had a unique `boot_id` and was logged 26–27 s after power-on.
- Each boot reported `640x480p60`, `clk[29000]`, SD SDR104 at 150 MHz, WiFi up, and no filtered errors.

## Stress/thermal

- 2-minute 4-core OpenSSL SHA256 load.
- CPU stayed at 1248–1296 MHz; SoC 76–82 °C, GPU 72–78 °C.
- DMC scaled 528 ↔ 786 (178 transitions each); GPU stayed at 400 MHz because the load was CPU-only.
- No thermal shutdown or new kernel errors. After stopping the load, cooling returned to state 0 and CPU to 1296 MHz.

## USB gadget

- `libcomposite` and `usb_f_mass_storage` modules are available; `modprobe libcomposite` creates `/sys/kernel/config/usb_gadget`.
- ConfigFS gadget creation with a `mass_storage.0` function works; UDC `ff300000.usb` was left unbound.
- USB host: the A-DATA flash drive enumerated as `sda`/`sda1`, mounted read-only, and its files were listed using `wifi_disable.sh` → OTG → `wifi_enable.sh`.
- WiFi returned after the switch; `wifi_monitor.service` is enabled/active and no blacklist leftovers remain.
- USB gadget mass-storage enumeration is **not validated**: two attempts (plain FAT image and MBR+FAT partition) left the UDC `not attached`. The Arch PC detected USB but no block device appeared. The OTG port appears host-only for data, or the cable/port does not provide device-role CC/ID signaling. Host mode works; gadget mode is not validated on this V30.
- The gadget wrapper's fallback restored WiFi; `wifi_monitor.service` is enabled/active and no blacklist leftovers remain.
- The DTB stays at `70cb8885`; no `vcc_host`/rumble change is needed.
- Applying the official `OTG_fix.sh` (`vcc_host` on GPIO0_B7, `rumble-gpio` on GPIO0_A0, PWM0 disabled) caused a **boot failure** on this V30. The validated `70cb8885` DTB was restored. Do not apply that fix blindly on this board.

## Benign warnings

- PVTM `failed to get rst` and GPU/DMC `Failed to get leakage` are normal on this SoC.
- `odroidgo3-joypad` floods dmesg with `joypad->level` debug prints; this is a driver debug issue, not a DTB issue.
- DMC probes before DFI; `devfreq-event : dfi` is missing.
- `rk-vcodec` lacks `clk_cabac` but initializes.
- `cpu cpu0: failed to find power_model node` also appears on the stock tree.
- `hp-ctl` lookup fails because the board has no headphone control GPIO.

## Not covered by this report

- Continuing the final cold-boot matrix to 30 cycles (10/10 completed).
- dArkOS RE testing.
- 78 Hz panel profile.
- SD card matrix with multiple cards.
- GPU load and long soak.
- Battery gauge calibration and low-battery behaviour.
- Physical labels for the five `BTN_TRIGGER_HAPPY` codes.

## Validation artifacts

- `docs/validation/cold-boot-matrix-2026-12-12.log` (pre-audio 13/13)
- `docs/validation/suspend-matrix-2026-12-12.log` (pre-audio 3/3)
- `docs/validation/cold-boot-matrix-final-2026-12-12.log` (final 10/10)
- `docs/validation/suspend-matrix-final-2026-12-12.log` (final 3/3)
- `docs/validation/otg-host-test-2026-12-12.log` (USB host / flash drive)
- `docs/validation/otg-gadget-test-2026-12-12.log` (USB gadget, plain image)
- `docs/validation/otg-gadget-test-partitioned-2026-12-12.log` (USB gadget, partitioned image)

The raw logs were archived here and removed from `/boot` after validation.

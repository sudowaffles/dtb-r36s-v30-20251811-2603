# Validation 2026-12-12

Board: R36S V30, 2025-11-18, PCB lot 2603
Kernel: 4.4.189 vendor
DTB: `/boot/rk3326-r36s-linux.dtb`, md5 `1a68a23a98a365b3485613aeb647859f`
Build source: `src/rk3326-r36s-v30-2603.dts`

## Boot and display

- `[verified]` Boot succeeds; model reports `R36S-V30 2025-11-18 2603`.
- `[verified]` DRM mode `640x480p60`, `clk[29000] real_clk[29000]`.
- `[verified]` Timing `H: 640 686 688 732`, `V: 480 645 647 661`.
- `[verified]` DSI link `192 x 4 Mbps`.
- `[verified]` No DSI underflow in the current boot.
- `[verified]` DSI deferred probe (`-517`) recovered and bound.

## GPIO

- `[verified]` GPIO77 is owned by sysfs (userspace bicolor LED).
- `[verified]` GPIO112 is owned by `reset-gpios` (panel reset).
- `[verified]` GPIO116 is owned by `spk-ctl`, output high (speaker amp enabled).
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

- `[verified]` `spk-ctl-gpios` parsed successfully; no `lookup for GPIO spk-ctl failed`.
- `[verified]` No `Failed to add route` messages.
- `[verified]` `speaker-test -c 2 -t sine -l 1 -D plughw:0,0` played both channels at 440 Hz.
- `[pending]` Audible confirmation from the operator.
- `[verified]` `hp-ctl` is still absent; headphone detect remains non-functional as before.

## Power, CPU, thermal, wireless

- `[verified]` CPU policy max is 1296 MHz.
- `[verified]` Thermal zones report about 65 C.
- `[verified]` Battery reports 3380 mAh, discharging, health good.
- `[verified]` RTL8188ETV USB WiFi is connected to the AP.
- `[verified]` GPU probed as `mali0`, current frequency 400 MHz.

## Known benign warnings

- PVTM `failed to get rst` and GPU/DMC `Failed to get leakage` are normal on
  this SoC.
- DMC probes before DFI; `devfreq-event : dfi` is missing.
- `rk-vcodec` lacks `clk_cabac` but initializes.
- `cpu cpu0: failed to find power_model node` also appears on the stock tree.
- `hp-ctl` lookup fails because the board has no headphone control GPIO.

## Pending validation

- Cold-boot matrix (target 30/30).
- Suspend/resume cycle.
- dArkOS RE test.
- Optional U-Boot DTB rebuild for 60 Hz.
- Optional 78 Hz panel profile.

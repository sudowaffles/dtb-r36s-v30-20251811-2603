# R36S V30 Hardware Notes

Short fact sheet used during development. See [hardware-reference.md](hardware-reference.md)
for the full reference and [qa-report-r36s-v30.md](qa-report-r36s-v30.md) for
the release evidence.

Facts below are marked `[verified]` when observed from the running device or from
the stock 2603 DTB. `[assumption]` marks engineering decisions that still need a
hardware test before release.

## Panel

- `[verified]` NV3051D 640x480, 4 DSI lanes, RGB888.
- `[verified]` Reset is GPIO112 (gpio3 RK_PC0), active-low.
- `[verified]` Stock 2603 DTB: 29 MHz, 46/2/44, 165/2/14, 59.94 Hz.
- `[verified]` Previous active DTB: 58 MHz, 300/200/300, 17/5/13, 78.2 Hz.
- `[verified]` The 763-byte init sequence is identical in stock and active DTBs.
- `[verified]` 60 Hz is the validated default: 10/10 final cold boots and 3/3
  RTC-wake suspend cycles. The 78 Hz profile is opt-in only and currently
  unvalidated.

## Power

- `[verified]` RK817 at I2C0 0x20.
- `[verified]` `vccio_sd` 1.8 V with U-Boot mode up to 3.3 V; `vcc_sd` 3.3 V.
- `[verified]` `vcc_lcd` 2.8 V; `vcc_backlight` 3.3 V.
- `[verified]` `vcc_ddr` reads 500 mV because DCDC3 uses feedback mode; this is not a fault.
- `[verified]` `vdd_arm` has no DVS; default policy is capped at 1296 MHz.

## GPIO

- `[verified]` GPIO77 is the bicolor LED (1 = red, 0 = green; default green, red is user-selectable).
- `[verified]` A separate red charge LED is hardware-driven and lights whenever the charger is connected; it has no GPIO or sysfs control.
- `[verified]` GPIO11 is `rk817_dc_det` (input, active high while charging), not an LED.
- `[verified]` GPIO17 is not an LED; the old heartbeat node was wrong.
- `[verified]` GPIO116 must stay unclaimed; forcing it high with `spk-ctl-gpios` mutes the speaker.
- `[verified]` GPIO112 is panel reset.
- `[verified]` GPIO86 is the headphone-detect input; it did not change during the audit.

## Audio

- `[verified]` The vendor RK817 codec has no analog DAPM widgets.
- `[verified]` `simple-audio-card,routing` produces route errors and must be removed.
- `[verified]` `use-ext-amplifier` exists in both kernels.
- `[verified]` An audible 440 Hz stereo test passed at volume 200 with the stock-like path.
- `[verified]` Do not add `spk-ctl-gpios`; the stock-like external amp is always-on with `use-ext-amplifier`, `spk-mute-delay-ms`, and `volume-min-db`.

## SD and storage

- `[verified]` Root is SD on `mmc0`, SDR104, 150 MHz, 4-bit, 1.8 V.
- `[verified]` No eMMC and no SPI NOR.
- `[verified]` `vccio_sd` and `vcc_sd` carry `uboot_mode` (1.8–3.3 V) and
  `vcc_sd` runs at 3.3 V.
- `[assumption]` The restored U-Boot 3.3 V sequence improves compatibility with
  cards that need a 3.3 V init. One SanDisk 64 GB card was tested; a wider card
  matrix is still pending.

## Compatibility contracts

- `[verified]` `model` is exposed as `/proc/cpuinfo Hardware`.
- `[verified]` dArkOS RE matches the model string against `r36_devices.ini`; the
  stock string `R36S-V30 2025-11-18 2603` is the one RE expects. Do not replace
  it with a descriptive name.
- `[verified]` The official patcher needs `opp-1296000000`, `opp-520000000`,
  `DCDC_REG2`, `rk817,battery`, and `button-adc-deadzone`.

## Decisions

- `[verified]` Default panel profile: 60 Hz / 29 MHz.
- `[verified]` CPU voltage ceiling: 1.35 V; the official patcher may raise it
  to 1.4 V for overclocking. The CPU policy itself is capped at 1296 MHz by
  `darkosen-oc`, not by the DTB.
- `[verified]` Battery: 3380 mAh, 3300 mV cutoff, stock 2603 OCV curve.
- `[verified]` Model string: stock V30 string for RE hardware detection.
- `[verified]` Battery percentage accuracy is a vendor-kernel limitation and is
  out of scope for this DTB. See [battery-gauge.md](battery-gauge.md).

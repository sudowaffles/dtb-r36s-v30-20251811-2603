# Validation Report — R36S V30 DTB

Date: 2026-12-13
Board: R36S V30, 2025-11-18, PCB lot 2603
Kernel: 4.4.189 vendor, `#1 SMP Thu Oct 1 02:03:12 UTC 2026`
Firmware: dArkOSen

## Test environment

| Item | Value |
|---|---|
| Kernel DTB tested | `/boot/rk3326-r36s-linux.dtb` |
| Kernel DTB MD5 | `70cb88853ab51e64d95e7fa64aee066f` |
| Build artifact match | byte-identical to `build/rk3326-r36s-linux.dtb` |
| U-Boot DTB tested | `/boot/rg351mp-uboot.dtb` |
| U-Boot DTB MD5 | `37f12e8af0c3648ea6133d1601d53875` |
| Build artifact match | byte-identical to `build/rg351mp-uboot.dtb` |
| Build source | `src/rk3326-r36s-v30-2603.dts` (vendor DTSI pinned in `vendor.lock`) |
| SD card | `SB64G`, manfid `0x03` (SanDisk), mmc0 SDR104 |
| Panel | NV3051D 640x480, 4-lane, 29 MHz |
| Raw log | `docs/validation/qa-2026-12-13.log` |

Both deployed DTBs are byte-identical to the repository build artifacts, so the tested binary is the reviewed source. No DTB was rebuilt or modified during validation.

> [!NOTE]
> Validation ran on kernel build `70cb8885`. The current build is `c2413bf6`; the only binary difference is the unused `led-low-color` string (`blue` → `green`). All build and patcher checks pass on both.

## Summary

| Test ID | Subsystem | Type | Result | Evidence / Notes |
|---|---|---|---|---|
| QA-01 | DTB identity | Auto | PASS | `model = R36S-V30 2025-11-18 2603`, `compatible = rockchip,rk3326-r36s-linux`, MD5 matches build |
| QA-02 | bootargs contract | Auto | PASS | DTB static `bootargs = [00]` (empty); runtime cmdline supplied by `boot.ini` |
| QA-03 | Boot health / dmesg | Auto | PASS | No DTB-attributable new errors; remainder is vendor-BSP and CFW noise |
| QA-04 | Display mode | Auto | PASS | `640x480p60`, connector `connected`, VOP `ACTIVE` |
| QA-05 | DSI clock / timing | Auto | PASS | `clk[29000] real_clk[29000]`, `H 640 686 688 732`, `V 480 645 647 661` |
| QA-06 | DSI underflow | Auto | PASS | Zero underflow; 3 `fifo` greps were dwmmc/dwc2 init strings |
| QA-07 | Deferred probe | Auto | PASS | `-517` on `ff450000.dsi` is transient; final state VOP `ACTIVE` @ 29 MHz |
| QA-08 | Audio routing | Auto | PASS | 0 `Failed to add route`; 0 `spk-ctl` properties; card + codec bound |
| QA-09 | Regulators | Auto | PASS | `vcc_sd` 1800→3300 mV, `vccio_sd` 1800/1800, `vdd_arm` 950–1350 mV |
| QA-10 | Battery gauge | Auto | KNOWN ISSUE | `charge_counter=0`; capacity jumps 59→100→62 %; `CURRENT_NOW` implausible |
| QA-11 | GPIO hygiene | Auto | PASS | 17 free, 77 sysfs LED, 86 hp-det, 112 panel reset, **116 unclaimed** |
| QA-12 | Storage / SARADC | Auto | PASS | SDR104, 4-bit, 1.80 V, 150 MHz; ADC 504–508 raw (≈1.8 mV span, no drift) |
| QA-13 | Patcher compatibility | Auto | PASS | `make patcher-dryrun`: all 7 anchors applied on a temp copy |
| QA-M01 | Backlight sweep | Manual | PASS | 8→160→8, `actual_brightness` tracked exactly; clean, no flicker/tearing |
| QA-M02 | Speaker audio | Manual | PASS | 440 Hz clear on both channels, no pop; 0 xruns, `period_size=12000` |
| QA-M03 | Controls & sticks | Manual | PASS | 17/17 joypad codes, 2/2 volume, power; all 4 axes −1800…+1800, centre 0 |
| QA-M04 | Charging | Manual | PASS | `Discharging→Charging` on plug, reverse in 3 s; `ac.online` correct |
| QA-M05 | LED | Manual | PASS | `gpio-77`: 1 = red, 0 = green, default green; separate red charge LED is hardware-driven |
| QA-M06 | Headphone jack detect | Manual | KNOWN ISSUE | No GPIO or `EV_SW` reaction; routing is a mechanical jack switch |
| QA-M07 | Suspend / resume | Manual | PASS | 3/3 rtcwake cycles, `rc=0`, resume ~409 ms, all subsystems recovered |
| QA-M08 | Cold boot | Manual | PASS | 4/4 cold boots, 4 distinct `boot_id`, 27 s uptime at log, zero errors |

Result: 19 PASS, 2 KNOWN ISSUE, 0 FAIL, 0 NOT RUN (21 checks total).

## Test details

### Audio output paths (QA-M02 / QA-M06)

Each output path was tested with the plug fully seated and removed.

| Condition | `HP` | `SPK` | `SPK_HP` |
|---|---|---|---|
| Plug out | speaker | speaker | speaker |
| Plug in (fully seated) | headphones | headphones | headphones |

`Playback Path` does not select a transducer. It only enables the codec output; which device actually sounds is decided by a mechanical switch contact inside the 3.5 mm jack, on a single shared amplifier output. Inserting a plug therefore always silences the speaker, which is the desired handheld behaviour, and it works with no software involvement.

The speaker amplifier is driven through `use-ext-amplifier`; `gpio-116` is deliberately unclaimed and is **not** the mute control. The `rk817-codec: lookup for GPIO spk-ctl failed` message is expected and benign — adding `spk-ctl-gpios` would mute the amp.

### Headphone jack detection (QA-M06)

Both stock and this DTB declare the same property:

```text
simple-audio-card,hp-det-gpio = <0xbb 0x16 0x01>;   /* GPIO2 22 = GPIO86, active-low */
```

It parses successfully at probe but never changes state. The input was sampled at 20 Hz with nanosecond timestamps for a full session (243 samples, all `hi`), and a snapshot/diff of all 28 tracked GPIOs across a plug insertion showed no pin changed. `event1` reported zero `EV_SW` events across five plug cycles, and the ALSA `Headphone Jack` control stayed `off`.

Conclusion: this board has no GPIO-based jack-detect signal. The `hp-det-gpio` property has no effect here, exactly as in the stock V30 DTB. The property is harmless but misleading, and should not be "fixed" by inventing polarity or alternate pins without hardware evidence.

Functional impact is low: the speaker is still muted on insertion because the mechanical jack switch does it, not software. The only real gap is that userspace (ES/RetroArch) cannot observe jack state, so it cannot react to a plug event — for example by switching an audio output setting.

### Patcher compatibility (QA-13)

`make patcher-dryrun` runs `/opt/system/Advanced/dArkOSen_dtb_patcher_v1.2.sh` against a copy of the DTB in a temporary directory, with the patcher's `SRC_DIR` and `TARGET` rewritten so `/boot` is never touched.

All seven compatibility anchors survived:

```text
ok   cpu OPP 1368 inserted
ok   cpu OPP 1512 inserted
ok   gpu OPP 600 inserted
ok   cpu max-volt raised to 1.4 V
ok   DCDC_REG2 raised to 1.4 V
ok   deadzone remains 384
ok   battery calibration applied
patcher dry-run passed
```

The `dtc` warnings emitted during the run come from the patcher recompiling the vendor tree and are pre-existing style/unit-address nits, not failures.

### Battery gauge (QA-10)

During one charge cycle, capacity moved 59 % → 60 % → **100 %** within 33 s, then **62 %** immediately after unplug, while voltage moved only 3.656 V → 3.938 V. `charge_counter` is always 0 and `CURRENT_NOW` reports ≈ −0.6 A at idle.

The cause is the vendor `rk817_battery.c` RG351P voltage hack plus the absence of `rk817_fg` from this kernel. This DTB declares `compatible = "rk817,battery"` while stock additionally lists `"rk817_fg"`; dropping the dead compatible is correct. This is a vendor-kernel limitation, not a DTB defect.

### LED (QA-M05)

There are two independent LEDs, and only one is software-visible.

**Power LED (bicolor, `gpio-77`)** — owned by `sysfs`, driven by ArkOS userspace, and never registered under `/sys/class/leds`. The colour mapping was established by driving the pin directly:

| `gpio-77` | Colour |
|---|---|
| `1` | red |
| `0` | green |

`fix_power_led` sets `0` at boot, so the default colour is green. The user can switch to red with `/usr/local/bin/Change LED to Red.sh`, which also swaps `batt_life_warning.py` to its `.red` variant so the choice persists. That daemon re-asserts the selected colour every 30 s and blinks red when capacity is at or below 10%.

**Charge LED (red)** — lights automatically whenever the charger is connected. It is entirely hardware-driven: no GPIO, no `/sys/class/leds` entry, and no DTB node. A GPIO snapshot/diff between charging and unplugged states showed exactly one pin change, and that pin is an input: `gpio-11` = `rk817_dc_det` (`dc_det_gpio = <0x5c 0x0b 0x00>`, active high while charging), which is how `ac/online` is derived.

When the charger is plugged in, both LEDs light — the power LED in its selected colour and the charge LED in red. If red is selected as the power colour, both LEDs look red and the indicator is brighter.

`gpio-17` is not claimed, so the old `heartbeat` assignment remains removed.

## Known limitations

1. **Headphone jack detection.** `hp-det-gpio` never asserts, and a GPIO snapshot/diff shows no pin reacts to insertion. Routing works only because the jack switch is mechanical. Restoring userspace jack awareness would require hardware investigation (whether the sense contact is wired at all) and is not a DTB change.
2. **Battery gauge.** Capacity and current reporting are unreliable because of the vendor kernel's voltage-based mapping. The DTB can keep a safe cutoff and plausible full-charge values, but cannot fix the percentage. See [battery-gauge.md](battery-gauge.md).

Neither limitation blocks normal use.

## Coverage

Suspend/resume (QA-M07) and cold boot (QA-M08) were re-run for this report:

- Suspend/resume: 3/3 cycles, resume about 409 ms, all subsystems recovered (display, DSI clock, SD SDR104, WiFi, audio, input, ES).
- Cold boot: 4/4 boots, each with a distinct `boot_id` and a 27 s uptime at the time of logging, which only occurs on a genuine power-on.

Not covered by this report:

- dArkOS RE
- 78 Hz panel profile
- wider SD-card matrix
- GPU load and long soak
- battery calibration and low-battery behaviour
- physical labels for the five `BTN_TRIGGER_HAPPY` codes

Raw logs: `docs/validation/suspend-matrix-2026-12-13.log` and `docs/validation/cold-boot-matrix-2026-12-13.log`. The cold-boot logger service used to collect this data was development tooling and was removed afterwards.

## Result

19 of 21 checks passed. The two remaining items are documented platform limitations, not regressions. Display, speaker audio, headphone routing, all 17 gamepad buttons, all four analog axes, charging detection, LED behaviour, suspend/resume, and cold boot all work as expected.

A listening test confirmed clean speaker and headphone output with no pop.

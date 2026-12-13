# QA Sign-Off — R36S V30 DTB

Date: 2026-12-13
Board: R36S V30, 2025-11-18, PCB lot 2603
Kernel: 4.4.189 vendor, `#1 SMP Thu Oct 1 02:03:12 UTC 2026`
Firmware under test: dArkOSen

## Test Environment

| Item | Value |
|---|---|
| Kernel DTB tested | `/boot/rk3326-r36s-linux.dtb` |
| Kernel DTB md5 | `70cb88853ab51e64d95e7fa64aee066f` |
| Build artifact match | byte-identical to `build/rk3326-r36s-linux.dtb` |
| U-Boot DTB tested | `/boot/rg351mp-uboot.dtb` |
| U-Boot DTB md5 | `37f12e8af0c3648ea6133d1601d53875` |
| Build artifact match | byte-identical to `build/rg351mp-uboot-60hz.dtb` |
| Repo HEAD | `b6640d5` (clean tree) |
| Build source | `src/rk3326-r36s-v30-2603.dts` (vendor DTSI pinned in `vendor.lock`) |
| SD card | `SB64G`, manfid `0x03` (SanDisk), mmc0 SDR104 |
| Panel | NV3051D 640x480, 4-lane, 29 MHz |
| Raw log | `docs/validation/qa-2026-12-13.log` |

Both deployed DTBs are byte-identical to the repository build artifacts, so the
tested binary is the reviewed source. No DTB was rebuilt or modified during QA.

## Summary

| Test ID | Subsystem | Type | Result | Evidence / Notes |
|---|---|---|---|---|
| QA-01 | DTB identity | Auto | PASS | `model = R36S-V30 2025-11-18 2603`, `compatible = rockchip,rk3326-r36s-linux`, md5 matches build |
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

Result counts: 19 PASS, 2 KNOWN ISSUE, 0 FAIL, 0 NOT RUN (21 checks total).

## Detail on the non-trivial results

### Audio output paths (QA-M02 / QA-M06)

Each output path was exercised independently, with the plug both fully seated
and removed. A repeat run was made after the first results disagreed, because
the plug had not been fully seated during the initial sweep.

| Condition | `HP` | `SPK` | `SPK_HP` |
|---|---|---|---|
| Plug out | speaker | speaker | speaker |
| Plug in (fully seated) | headphones | headphones | headphones |

`Playback Path` does not select a transducer. It only enables the codec output;
which device actually sounds is decided by a mechanical switch contact inside
the 3.5 mm jack, on a single shared amplifier output. Inserting a plug therefore
always silences the speaker, which is the desired handheld behaviour, and it
works with no software involvement.

The earlier reading of "`SPK` played the speaker while plugged" was a test
artefact: the plug was not fully inserted, so the switch had not actuated. After
firm insertion the result was reproducible across two runs.

The speaker amplifier is driven through `use-ext-amplifier`; `gpio-116` is
deliberately unclaimed and is **not** the mute control. The
`rk817-codec: lookup for GPIO spk-ctl failed` message is expected and benign —
adding `spk-ctl-gpios` would mute the amp.

### Headphone jack detection (QA-M06)

Both stock and this DTB declare the same property:

```
simple-audio-card,hp-det-gpio = <0xbb 0x16 0x01>;   /* GPIO2 22 = GPIO86, active-low */
```

It parses successfully at probe but never changes state. This was re-tested
rigorously after the first pass: `gpio-86` was sampled at 20 Hz with
nanosecond timestamps for a full session (243 samples, all `hi`), and a
snapshot/diff of **all 28 tracked GPIOs** across a plug insertion showed
**no pin changed at all**. `event1` reported zero `EV_SW` events across five
plug cycles, and the ALSA `Headphone Jack` control stayed `off`.

Conclusion: this board has **no GPIO-based jack detect signal**. The
`hp-det-gpio` property is inert here, exactly as in the stock V30 DTB. The
property is harmless but misleading, and should not be "fixed" by inventing
polarity or alternate pins without hardware evidence.

Functional impact is low: the speaker is still muted on insertion, because that
is done by the mechanical jack switch rather than by software. The only real
gap is that userspace (ES/RetroArch) cannot observe jack state, so it cannot
react to a plug event — for example by switching an audio output setting.

### Patcher compatibility (QA-13)

`make patcher-dryrun` runs `/opt/system/Advanced/dArkOSen_dtb_patcher_v1.2.sh`
against a copy of the DTB in a temporary directory, with the patcher's `SRC_DIR`
and `TARGET` rewritten so `/boot` is never touched.

All seven compatibility anchors survived:

```
ok   cpu OPP 1368 inserted
ok   cpu OPP 1512 inserted
ok   gpu OPP 600 inserted
ok   cpu max-volt raised to 1.4 V
ok   DCDC_REG2 raised to 1.4 V
ok   deadzone remains 384
ok   battery calibration applied
patcher dry-run passed
```

The `dtc` warnings emitted during the run come from the patcher recompiling the
vendor tree and are pre-existing style/unit-address nits, not failures.

### Battery gauge (QA-10)

Observed during a single charge cycle: 59 % → 60 % → **100 %** within 33 s, then
**62 %** immediately after unplug, with voltage moving only 3.656 V → 3.938 V.
`charge_counter` is always 0 and `CURRENT_NOW` reports ≈ −0.6 A at idle.

Root cause is the vendor `rk817_battery.c` RG351P voltage hack plus the absence
of `rk817_fg` from this kernel. This DTB intentionally declares
`compatible = "rk817,battery"` while stock additionally lists `"rk817_fg"`;
dropping the dead compatible is correct. Not a DTB defect and out of scope for
this project.

### LED (QA-M05)

There are **two independent LEDs**, and only one is software-visible.

**1. Power LED (bicolor, `gpio-77`)** — owned by `sysfs`, driven by ArkOS
userspace, and never registered under `/sys/class/leds`. The colour mapping was
established by driving the pin directly:

| `gpio-77` | Colour |
|---|---|
| `1` | red |
| `0` | green |

`fix_power_led` sets `0` at boot, so the **default colour is green**. The user
can switch to red with `/usr/local/bin/Change LED to Red.sh`, which also swaps
`batt_life_warning.py` to its `.red` variant so the choice persists. That daemon
re-asserts the selected colour every 30 s and blinks red when capacity is at or
below 10%.

**2. Charge LED (red)** — lights automatically whenever the charger is
connected. It is entirely hardware-driven: no GPIO, no `/sys/class/leds` entry,
and no DTB node. A GPIO snapshot/diff between charging and unplugged states
showed exactly one pin change, and that pin is an input:
`gpio-11` = `rk817_dc_det` (`dc_det_gpio = <0x5c 0x0b 0x00>`, active high while
charging), which is how `ac/online` is derived.

Consequence: when the charger is plugged in, both LEDs light — the power LED in
its selected colour and the charge LED in red. If the user has selected red as
the power colour, the result is two red LEDs and a visibly brighter indicator.

An earlier interpretation in this session, that `gpio-77` itself tracked charge
state, was wrong; a later statement that the device has no charge indicator at
all was also wrong. The charge indicator exists, but it is hardware and
invisible to software.

`gpio-17` is **not** claimed, so the earlier erroneous `heartbeat` assignment
has not regressed.

## Failed items and actionable fixes

No blockers. Three follow-ups, all pre-existing and none DTB-blocking:

1. **Documentation defect (should fix).**
   `docs/validation-2026-12-12.md` states *"GPIO116 is owned by `spk-ctl`,
   output high"*. Runtime contradicts this: the codec's `spk-ctl` lookup fails
   and `gpio-116` is absent from `debugfs`. Correct wording: "GPIO116 is
   unclaimed by design and must stay unclaimed."

2. **Jack detection (known limitation, stock parity).**
   `hp-det-gpio` never asserts, and a full GPIO snapshot/diff proves no pin
   reacts to insertion. Routing works only because the jack switch is
   mechanical. Restoring userspace jack awareness would require hardware
   investigation (whether the sense contact is wired at all) and is **not** a
   DTB change. Keep documented so no future contributor "fixes" it by inventing
   a property.

3. **Battery gauge (known limitation, out of scope).**
   Capacity and current reporting are unreliable. Already documented in
   `docs/battery-gauge.md`; do not attempt to correct from the DTB.

## Scope statement

Both deferred items were re-executed in this session on this DTB:

- Suspend/resume (QA-M07): 3/3 cycles, resume ~409 ms, all subsystems
  recovered (display, DSI clock, SD SDR104, WiFi, audio, input, ES).
- Cold boot (QA-M08): 4/4 boots, each with a distinct `boot_id` and a 27 s
  uptime at the time of logging, which only occurs on a genuine power-on.

Raw logs: `docs/validation/suspend-matrix-2026-12-13.log` and
`docs/validation/cold-boot-matrix-2026-12-13.log`. The cold-boot logger service
used to collect this data is test-only tooling and was removed afterwards.

## Final verdict

**GO FOR RELEASE.**

The tested DTB is byte-identical to the reviewed build, all 13 automated checks
pass apart from two documented platform limitations, and the manual sweep
confirms display, speaker audio, headphone routing, all 17 gamepad buttons, all
four analog axes, charging detection, LED behaviour, 3/3 suspend cycles, and 4/4
cold boots.

The audio fix in `70cb8885` is now confirmed by human listening — speaker and
headphone paths both produce clean output with no pop — which was the one
outstanding risk carried over from the 2026-12-12 validation.

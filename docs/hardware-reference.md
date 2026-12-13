# R36S V30 Hardware Reference

Board: R36S V30, 2025-11-18, PCB lot 2603
SoC: Rockchip RK3326 (4× Cortex-A35, Mali-G31 MP2)
PMIC: RK817 at I2C0 `0x20`
Kernel: vendor Rockchip 4.4.189, aarch64
DTB source: `src/rk3326-r36s-v30-2603.dts`

This document consolidates the verified hardware facts for this board in English. It is the deep reference behind the main [README](../README.md). The original Indonesian audit documents remain in `archive/docs/` as provenance and are not duplicated here.

All runtime checks are read-only.

## 1. Board identity and boot contract

| Item | Value | Evidence |
|---|---|---|
| Model | `R36S-V30 2025-11-18 2603` | `/proc/device-tree/model` |
| Compatible | `rockchip,rk3326-r36s-linux`, `rockchip,rk3326` | `/proc/device-tree/compatible` |
| Kernel DTB | `rk3326-r36s-linux.dtb` | `/boot` |
| U-Boot DTB | `rg351mp-uboot.dtb` | `/boot`, loaded by the bootloader |
| Boot config | `boot.ini` | loads the kernel DTB by exact file name |
| Stock DTB MD5 | `a5e03533b03de7206364f8339581b4b1` | `/boot/dtb/r36s/R36S-V30 2025-18-11 2603/` |
| Project DTB MD5 | `c2413bf62ee5994c6acc16451f279b70` | `build/rk3326-r36s-linux.dtb` |
| Project U-Boot MD5 | `37f12e8af0c3648ea6133d1601d53875` | `build/rg351mp-uboot.dtb` |

### 1.1 `boot.ini` file-name contract

U-Boot loads the kernel DTB by the name written on one line:

```text
load mmc 1:1 ${dtb_loadaddr} rk3326-r36s-linux.dtb
```

Consequences:

- Keep the installed DTB named `rk3326-r36s-linux.dtb`.
- A missing file stops the boot at U-Boot; a different file boots a different DTB.
- `rg351mp-uboot.dtb` is never referenced by `boot.ini`; the bootloader loads it itself.
- The reference file is `boot/boot.ini`. Verify with `make bootini-check`; install it only when its `root=` line matches your image (`CONFIRM=yes make install-bootini`).

`chosen.bootargs` in the DTB is empty. The CFW `boot.ini` supplies the real command line (`root=/dev/mmcblk0p2`, `max_cpufreq=1512`, `boot_cpufreq=1296`, and so on).

## 2. Power rails

Topology:

```text
1S Li-ion battery (3.0–4.2 V)
└── VSYS / vcc3v8_sys (fixed 3.8 V, always on)
    ├── RK817 VCC1..VCC8
    │   ├── DCDC1  vdd_logic     950–1150 mV  → GPU, DMC, VPU, logic
    │   ├── DCDC2  vdd_arm       950–1350 mV  → CPU cluster
    │   ├── DCDC3  vcc_ddr       feedback mode → DDR3L
    │   ├── DCDC4  vcc_3v3       3300 mV      → io-domains vccio3–6
    │   ├── LDO4   vcc3v3_pmu    3300 mV      → PMU io-domains
    │   ├── LDO5   vccio_sd      1800 mV      → SD IO (vqmmc)
    │   ├── LDO6   vcc_sd        1800–3300 mV → SD card power (vmmc)
    │   ├── LDO7   vcc_backlight 3300 mV      → backlight
    │   ├── LDO8   vcc_lcd       2800 mV      → panel VDD
    │   └── LDO9   vcc_wifi      3300 mV      → WiFi rail
    └── BOOST 5.0–5.4 V → OTG_SWITCH → VBUS
```

### 2.1 Rail table

| Rail | Block | DT range | Runtime | Notes |
|---|---|---|---|---|
| `vcc3v8_sys` | fixed | 3.8 V | 3800 mV | system rail from battery/charger |
| `vdd_logic` | DCDC1 | 950–1150 mV | 1025 mV | GPU, DMC, VPU |
| `vdd_arm` | DCDC2 | 950–1350 mV | 1300 mV | CPU; no DVS |
| `vcc_ddr` | DCDC3 | none | 500 mV (artifact) | feedback mode; **never trust the readback** |
| `vcc_3v3` | DCDC4 | 3300 mV | 3300 mV | four io-domains |
| `vcc_1v0` | LDO1 | 1000 mV | 1000 mV | no registered consumer |
| `vcc1v8_soc` | LDO2 | 1800 mV | 1800 mV | SARADC and analog |
| `vcc1v0_soc` | LDO3 | 1000 mV | 1000 mV | core SOC |
| `vcc3v3_pmu` | LDO4 | 3300 mV | 3300 mV | PMU io-domains |
| `vccio_sd` | LDO5 | 1800 mV fixed | 1800 mV | SD IO; U-Boot mode up to 3.3 V |
| `vcc_sd` | LDO6 | 1800–3300 mV | 3300 mV | SD card power; U-Boot mode up to 3.3 V |
| `vcc_backlight` | LDO7 | 3300 mV | 3300 mV | PWM backlight |
| `vcc_lcd` | LDO8 | 2800 mV | 2800 mV | panel VDD |
| `vcc_wifi` | LDO9 | 3300 mV | 3300 mV | WiFi rail |
| `boost` | BOOST | 5000–5400 mV | 5000 mV | OTG VBUS |
| `otg_switch` | switch | — | 5000 mV | enables VBUS |

`vccio_sd` and `vcc_sd` carry `uboot_mode` with a U-Boot range of 1.8–3.3 V. That is the stock V30 behaviour and is required by cards that need a 3.3 V initialisation. At run time the card settles at SDR104, 1.8 V signalling, 150 MHz.

> [!WARNING]
> Do not change `vcc_ddr`, `vdd_arm` voltage, DDR timing, or PMIC rails without a measurement or a stock reference. A wrong rail can stop the boot.

## 3. Panel

| Property | Value |
|---|---|
| Controller | NV3051D |
| Resolution | 640×480 |
| Interface | MIPI DSI, 4 lanes, RGB888 |
| Link | 192 × 4 Mbps |
| Pixel clock | 29 MHz |
| Refresh | 59.94 Hz (60 Hz nominal) |
| Timing | H 640/46/2/44, V 480/165/2/14 |
| Reset | GPIO112 (gpio3 RK_PC0), active low |
| Panel VDD | `vcc_lcd` 2.8 V |
| Backlight | PWM1, 15.94 kHz, `vcc_backlight` 3.3 V |
| Init sequence | 763 words, identical to stock V30 |

The panel timing matches the ArkOS "Panel 4" NV3051D profile. It is not a generic R36S timing: other revisions and panel variants use different values.

### 3.1 Display pipeline

- `dsi` is enabled, `simple-panel-dsi`, 4 lanes, RGB888.
- `dsi_in_vopb` and `route_dsi` are enabled; VOPB drives the DSI output.
- Backlight defaults to level 51 of 0–160, matching the stock 2603 DTB.
- DSI deferred probe (`-517`) is transient and recovers; final state is VOP active at 29 MHz.
- No DSI underflow was observed during validation.

The U-Boot DTB uses the same panel timing properties, so the boot logo and Linux run at the same mode. Only the timing properties differ from the shipped U-Boot DTB; the init sequence, backlight, and regulators are unchanged.

### 3.2 Panel quirks

- A 78 Hz profile exists in the archived DTB (58 MHz, 300/200/300, 17/5/13). It is not the default and has no current validation.
- Wrong panel timing usually shows as a black screen, not a corrupt image. Restore the backup.
- Do not add `elida,kd35t133`; this is not that panel. `make check` asserts its absence.

## 4. GPIO map

Global number = bank base + pin, where `gpio0 = 0`, `gpio1 = 32`, `gpio2 = 64`, `gpio3 = 96`. RK817 GPIOs are 509–511.

### 4.1 Pins that matter

| GPIO | Bank/pin | Function | Owner | Notes |
|---|---|---|---|---|
| 3 | gpio0 RK_PA3 | SD card detect | `cd` | card inserted = low |
| 4 | gpio0 RK_PA4 | PMIC sleep/reset | PMIC pinctrl | do not reuse |
| 8/9 | gpio0 RK_PB0/1 | I2C0 SCL/SDA | RK817 bus | PMIC control |
| 10 | gpio0 RK_PB2 | PMIC IRQ | `rk817` | level low, IRQ 52 |
| 11 | gpio0 RK_PB3 | DC detect | `rk817_dc_det` | input, active high while charging |
| 15 | gpio0 RK_PB7 | PWM0 | rumble | motor not populated |
| 16 | gpio0 RK_PC0 | PWM1 | backlight | 15.94 kHz |
| 17 | gpio0 RK_PC1 | unused | — | **not** an LED |
| 18/19 | gpio0 RK_PC2/3 | I2C1 | external header | 400 kHz |
| 34/37/38/39 | gpio1 PA2/PA5/PA6/PA7 | A/B/Y/X | joypad | active low |
| 44–47 | gpio1 PB4–PB7 | D-pad | joypad | active low |
| 58–63 | gpio1 PD2–PD7 | SD data/clock/cmd | `ff370000.dwmmc` | root card |
| 64/65 | gpio2 PA0/PA1 | Volume up/down | `gpio-keys` | active low |
| 66/67/68 | gpio2 PA2/PA3/PA4 | F3/F4/F5 | joypad | thumb L/R, function |
| 70/71 | gpio2 PA6/PA7 | L1/R1 | joypad | |
| 76/78 | gpio2 PB4/PB6 | UART2 console | `fiq-debugger` | `ttyFIQ0` |
| 77 | gpio2 PB5 | Power LED | `sysfs` | 1 = red, 0 = green |
| 81–85 | gpio2 PC1–PC5 | I2S1 | audio | LRCK/SCLK/MCLK/SDO/SDI |
| 86 | gpio2 PC6 | Headphone detect | `hp-det` | input, active low; inert on this board |
| 104/107/109 | gpio3 PB0/PB3/PB5 | Analog mux | joypad | select A/B, enable |
| 105/106/108/111 | gpio3 PB1/PB2/PB4/PB7 | Select/L2/Start/R2 | joypad | |
| 110 | gpio3 PB6 | SDIO card detect | `cd` | debounce unsupported |
| 112 | gpio3 PC0 | Panel reset | `reset-gpios` | active low |
| 116 | gpio3 PC4 | **unclaimed** | — | driving high **mutes** the speaker |

Full pin dump and pinctrl groups are in `archive/docs/r36s-v30-hardware-reference.md` §2. The table above is the set that a DTB author is likely to touch.

### 4.2 Traps

1. **GPIO77 is the power LED.** ArkOS userspace drives it through sysfs (`1` = red, `0` = green; default green). It is not registered under `/sys/class/leds`. The DTB says `led-low-color = "green"`; the stock DTB said `"blue"`, which did not match this hardware. The vendor kernel exposes no consumer for this property.
2. **GPIO17 is not an LED.** The archived DTB attached a `heartbeat` trigger there. This DTB removes it. Other variants use GPIO17 as `bat_low_gpio`; this board does not.
3. **GPIO116 must stay unclaimed.** This DTB has no `spk-ctl-gpios`. Forcing the pin high mutes the amplifier. The stock-like `use-ext-amplifier` path works with the pin free.
4. **GPIO110 has no debounce.** The vendor pinctrl driver reports missing `set_debounce`; rely on `card-detect-delay` (800 ms).
5. **GPIO10 is the PMIC IRQ.** Do not use it as a normal GPIO.
6. **GPIO112 is active-low reset.** Level 1 means "not in reset".

Quick verification:

```bash
sudo cat /sys/kernel/debug/gpio
sudo cat /sys/kernel/debug/pinctrl/*/pinmux-pins
sudo cat /sys/kernel/debug/pinctrl/*/pinconf-pins
grep -E 'gpio0|rk817' /proc/interrupts
```

## 5. Audio

| Property | Value |
|---|---|
| Card | `simple-audio-card`, name `rockchip,rk817-codec` |
| CPU DAI | `i2s1_2ch` |
| Codec | `rockchip,rk817-codec` |
| MCLK | 256 × fs |
| Amplifier | `use-ext-amplifier`, always on |
| Mute delay | 50 ms |
| Minimum volume | `volume-min-db = 32` |
| HP volume | 20 |
| SPK volume | 3 |
| Routing property | **absent** |
| `spk-ctl-gpios` | **absent** |

The vendor codec has no analog DAPM widgets. `simple-audio-card,routing` produces `Failed to add route` errors and must stay removed. The archived 78 Hz DTB still had routing and no external amplifier, which is why it was silent.

### 5.1 Output paths

`Playback Path` enables the codec output; it does not choose a transducer. A mechanical switch inside the 3.5 mm jack mutes the speaker when a plug is inserted, on a shared amplifier output.

| Condition | HP | SPK | SPK_HP |
|---|---|---|---|
| Plug out | speaker | speaker | speaker |
| Plug in (fully seated) | headphones | headphones | headphones |

An audible 440 Hz stereo test passed at volume 200 with zero xruns and `period_size=12000`.

### 5.2 Jack detection

`simple-audio-card,hp-det-gpio` points at GPIO86, active low, exactly as in the stock DTB. It parses at probe but never changes state:

- GPIO86 was sampled at 20 Hz for a full session; all 243 samples were high.
- A snapshot/diff of all 28 tracked GPIOs across a plug insertion showed no pin change.
- `event1` reported zero `EV_SW` events across five plug cycles.
- The ALSA `Headphone Jack` control stayed off.

This board has no GPIO-based jack-detect signal. The property is inert but harmless, and it is kept for stock parity. Do not invent a new polarity or pin without hardware evidence.

## 6. Storage

| Item | Value |
|---|---|
| Root device | `mmc0`, SD card |
| Mode | SDR104, 4-bit, 1.8 V signalling, 150 MHz |
| Card detect | GPIO3 |
| `vqmmc` | `vccio_sd` 1.8 V |
| `vmmc` | `vcc_sd` 3.3 V (1.8 V during U-Boot init) |
| eMMC | none |
| SPI NOR | none |

Both `dwmmc` nodes (`ff370000` and `ff380000`) use `vccio_sd` and `vcc_sd`. The SDIO node is present but has no card in normal use.

Storage testing used one SanDisk 64 GB card (`SB64G`). A wider card matrix has not been run; cards that need a different initial voltage may behave differently.

## 7. Battery and charger

| Property | Value |
|---|---|
| Compatible | `rk817,battery` |
| Design capacity | 3380 mAh |
| Design qmax | 3718 mAh |
| Shutdown threshold | 3300 mV |
| OCV table | 3300…4046 mV, 21 points, identical to stock |
| Charger | `rk817,charger`, 1.5 A input, 2.0 A charge, 4.2 V |
| DC detect | GPIO11, active high |
| `charge_counter` | always 0 |

The capacity percentage does **not** come from this table. The vendor `rk817_battery.c` contains an RG351P-specific function:

```c
#define RG351_BAT_MAX_VOLTAGE 3900
#define RG351_BAT_MIN_VOLTAGE 3300
return (pre_voltage - MIN) / ((MAX - MIN) / 100);
```

The original `dsoc` path is commented out. As a result:

- The percentage is a voltmeter from 3300 mV (0 %) to 3900 mV (100 %), not a coulomb count.
- Charge current lifts the terminal voltage, so the reading reaches 100 % early and drops on unplug.
- `POWER_SUPPLY_CHARGE_COUNTER` returns a counter that is never updated.

The DTB's only job is to keep a safe threshold and plausible full-charge values. Changing `ocv_table` cannot remove the jump. See [battery-gauge.md](battery-gauge.md) for the full analysis.

> [!WARNING]
> Keep the 3300 mV cutoff. Do not lower it to chase a percentage.

## 8. LEDs

There are two independent LEDs, and only one is software-visible.

| LED | Control | Behaviour |
|---|---|---|
| Power (bicolor) | GPIO77 via sysfs | `1` = red, `0` = green; default green |
| Charge (red) | hardware only | lights whenever the charger is connected |

- The power LED is not in `/sys/class/leds`. ArkOS userspace drives the pin and re-asserts the chosen colour every 30 s.
- `/usr/local/bin/Change LED to Red.sh` and `Change LED to Green.sh` switch the power colour; `fix_power_led` applies the default at boot.
- `batt_life_warning.py` blinks red at or below 10 % capacity.
- The charge LED has no GPIO, no sysfs entry, and no DTB node. GPIO11 is an input (`rk817_dc_det`), not an LED.
- When charging, both LEDs light. If red is selected for the power LED, the indicator looks like two red LEDs.

## 9. Input

| Device | Event | Contents |
|---|---|---|
| `GO-Super Gamepad` | `event2` | A/B/X/Y, D-pad, L1/R1/L2/R2, Start/Select/Function/Thumbs, ABS_X/Y/RX/RY |
| `odroidgo3-keys` | `event3` | Volume up, volume down |

- The joypad uses `odroidgo3-joypad`, a polled driver (10 ms).
- Analog mux: `amux-count = 4`, `button-adc-scale = 2`, deadzone 384, fuzz/flat 32.
- Both sticks report −1800…+1800 with centre 0.
- Force-feedback capabilities are present, but the rumble motor is not populated on this unit.
- The joypad driver floods dmesg with `joypad->level` debug prints; that is a driver issue, not a DTB issue.

## 10. Suspend, thermal, wireless

- Suspend reaches `Suspended for 4.315 s`; devices suspend in 205 ms and resume in 412 ms.
- RTC wake via `/dev/rtc0` (`rk808-rtc`): 3/3 cycles, about 409 ms resume.
- DSI re-links at 192 × 4 Mbps after resume; display returns to `640x480p60`.
- SD re-initialises from 400 kHz to 150 MHz SDR104.
- WiFi reconnects after the USB controller re-enumerates.
- Thermal zones report about 65 °C.
- WiFi is an RTL8188ETV USB module; `vcc_wifi` (LDO9) is present and enabled but has no registered consumer.
- The OTG port works as a host. USB gadget mode did not enumerate. The OTG port appears host-only on this unit.

## 11. Compatibility contracts

These must not drift:

| Contract | Requirement |
|---|---|
| Model string | `R36S-V30 2025-11-18 2603` — used by dArkOS RE hardware detection |
| `bootargs` | empty in the DTB; CFW `boot.ini` supplies the command line |
| Kernel DTB name | `rk3326-r36s-linux.dtb`, referenced by `boot.ini` |
| Patcher anchors | `opp-1296000000`, `opp-520000000`, `rockchip,max-volt`, `DCDC_REG2` max microvolt, `rk817,battery` + `design_capacity`, `button-adc-deadzone` |
| CPU voltage ceiling | `rockchip,max-volt = 1.35 V`; the official patcher may raise it to 1.4 V for overclocking |
| CPU clock | dArkOSen `darkosen-oc` caps the policy at 1296 MHz; the DTB does not raise it |
| Audio | no `simple-audio-card,routing`; no `spk-ctl-gpios` |
| LED | no GPIO17 heartbeat; no `bat_low_gpio` on GPIO77 |
| SD | `uboot_mode` present on LDO5/LDO6 |
| Panel | 29 MHz NV3051D timing; no `elida,kd35t133` |

`make check` asserts all of these. `make patcher-dryrun` applies the seven official patcher anchors to a temporary copy and must pass before release.

## 12. Verification commands

```bash
# DTB identity
cat /proc/device-tree/model
cat /proc/device-tree/compatible

# Display
cat /sys/kernel/debug/dri/*/state 2>/dev/null | head
dmesg | grep -Ei 'dsi|vop|panel'

# GPIO and pinctrl
sudo cat /sys/kernel/debug/gpio
sudo cat /sys/kernel/debug/pinctrl/*/pinmux-pins

# Regulators
sudo cat /sys/kernel/debug/regulator/regulator_summary

# Audio
aplay -l
dmesg | grep -i 'Failed to add route'

# SD
dmesg | grep -Ei 'mmc0|sdhci|dwmmc'

# Battery and charger
cat /sys/class/power_supply/*/uevent

# Repo checks
make check
make bootini-check
make validate
```

## 13. Sources

- `docs/qa-report-r36s-v30.md` — validation report, 19 PASS / 2 known limitations.
- `docs/validation-2026-12-12.md` — cold boot, suspend, audio, LED, and OTG evidence.
- `docs/battery-gauge.md` — gauge root cause and driver excerpts.
- `archive/docs/r36s-v30-hardware-reference.md` — original full pin/rail reference (Indonesian).
- `archive/docs/rk3326-r36s-v30-audit.md` — deep audit of the older 78 Hz DTB (Indonesian).

Values reflect the tested unit. Re-check GPIO ownership and regulator state on your own board.

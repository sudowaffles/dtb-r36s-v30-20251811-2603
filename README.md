# R36S V30 (RK3326) DTB

Rebased Device Tree for the R36S V30, PCB lot 2603 (2025-11-18). The target is
the vendor Rockchip Linux 4.4 kernel used by both dArkOSen and dArkOS RE.

This is a board-specific DTB, not a patched copy of a stock DTB. The reference
DTBs live in `archive/` and are kept for regression comparison only.

## Layout

```text
src/                 board DTS + pinned vendor DTSI
build/               generated DTBs (not committed)
scripts/             fetch, check, diff, patcher dry-run, install, runtime checks
archive/             reference docs and DTBs (read-only)
docs/                English hardware notes and decisions
AGENTS.md            workspace instructions for coding agents
vendor.lock          pinned vendor source commit and file list
```

## Prerequisites

- `dtc` (tested with 1.7.2)
- `cpp`
- `make`
- Passwordless `sudo` only for runtime checks and installation

No cross-compiler is required to build the DTB.

## Build

```bash
make vendor     # only if src/vendor is missing
make dtb
make check
```

The default profile is 60 Hz / 29 MHz. The 78 Hz profile is intentionally not
built by default.

## Verify

```bash
make check
make diff REF="/boot/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb"
make patcher-dryrun
make validate
```

`make patcher-dryrun` runs the official `dArkOSen_dtb_patcher_v1.2.sh` against a
temporary copy, so `/boot` is never touched.

## Install and recovery

```bash
CONFIRM=yes make install
```

The installer always writes a timestamped `.bak` next to the target. Keep the
FAT `/boot` partition readable from a PC so a known-good DTB can be restored if
a test image fails to boot.

## U-Boot DTB (60 Hz)

The kernel DTB and the U-Boot DTB are separate files. To remove the 78 Hz to
60 Hz mode switch at boot:

```bash
scripts/uboot-60hz.sh
CONFIRM=yes scripts/install-uboot.sh build/rg351mp-uboot-60hz.dtb
```

`uboot-60hz.sh` changes only the panel timing properties in a copy of the
shipped U-Boot DTB. `install-uboot.sh` always writes a timestamped `.bak` next
to `/boot/rg351mp-uboot.dtb`.

## Validation

```bash
make validate
bash scripts/cold-boot-report.sh
bash scripts/suspend-report.sh
```

Scripts under `scripts/` that install services, switch WiFi/OTG, or suspend
the device are validation-only. They are not part of the DTB release and may
modify the running OS when invoked. See `scripts/README.md`.

The current validated profile is 60 Hz/29 MHz for both the kernel and U-Boot
DTBs: 10/10 final cold boots (13/13 pre-audio), 3/3 final RTC-wake suspend
cycles, SD SDR104 at 3.3 V, and the always-on speaker amplifier path
(`use-ext-amplifier` without `spk-ctl-gpios`). Raw logs are archived under
`docs/validation/`.

## Hardware quirks

- Panel is NV3051D 640x480. Stock 2603 timing is 29 MHz / 60 Hz; the previous
  active DTB used 58 MHz / 78 Hz.
- LED is GPIO77 (userspace: 1 = red, 0 = green; default green). GPIO17 is not an LED.
- A separate red charge LED is hardware-driven and lights whenever the charger is connected. GPIO11 is `rk817_dc_det`, an input, not an LED.
- Speaker amp must stay always-on: do not add `spk-ctl-gpios`; driving GPIO116 high mutes it. Use `use-ext-amplifier`, `spk-mute-delay-ms`, and `volume-min-db`.
- `vcc_ddr` readback is invalid because DCDC3 runs in feedback mode.
- The vendor RK817 codec has no analog DAPM widgets, so
  `simple-audio-card,routing` must stay removed.
- The official patcher expects `opp-1296000000`, `opp-520000000`, `DCDC_REG2`,
  `rk817,battery`, and `button-adc-deadzone`; keep those anchors.
- Battery gauge is a known kernel/dArkOSen limitation: the vendor
  `rk817_battery.c` uses a 3300-3900 mV linear hack and ignores the fuel gauge.
  The DTB cannot fix it; this project does not modify `batteryplus`, the LED
  scripts, or the kernel. Native sysfs capacity still jumps. Calibration is
  dArkOSen-specific and out of scope.
- Do not apply `OTG_fix.sh` on this V30: its `vcc_host`/GPIO15 and
  `rumble-gpio`/GPIO0 changes caused a boot failure. Use the dArkOSen
  `wifi_disable.sh` / `toggle_wifi.sh` USB port switch instead.

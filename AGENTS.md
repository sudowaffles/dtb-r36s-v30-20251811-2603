# AGENTS.md — R36S V30 (RK3326) DTB workspace

## What this workspace is
- Current state: git repo with `src/` (board DTS + pinned vendor DTSI), `build/` (generated DTBs), `scripts/`, `docs/`, and `archive/docs/` (legacy audit docs).
- Board DTS: `src/rk3326-r36s-v30-2603.dts`. Vendor source is pinned in `vendor.lock`.
- Validated: kernel and U-Boot DTBs at 60 Hz/29 MHz; 10/10 final cold boots (13/13 pre-audio) and 3/3 final RTC-wake suspend cycles (2026-12-12).
- Goal: author/rebase a clean **vendor Linux 4.4** DTB for this board that works on both **dArkOSen** and **dArkOS RE**. The stock V30 DTB is the fact source and regression reference, not a base to patch.
- Read first: `archive/docs/r36s-v30-hardware-reference.md` (rails/GPIO/panel) and `archive/docs/rk3326-r36s-v30-audit.md` (deep audit). The legacy docs are Indonesian; new docs must be English.

## This host IS the target device
- `uname -m` = `aarch64`, kernel `4.4.189`, `/proc/device-tree/model` = `R36S-V30 2025-11-18 2603`.
- Runtime truth is available and preferred over prose: `/proc/device-tree`, `/sys/kernel/debug/{gpio,pinctrl,dri,regulator}`, `dmesg`, and passwordless `sudo -n`.
- Active DTBs: kernel `/boot/rk3326-r36s-linux.dtb` (md5 `70cb8885…`, 60 Hz; source build `c2413bf6…` adds only the LED label fix) and U-Boot `/boot/rg351mp-uboot.dtb` (md5 `37f12e8a…`, 60 Hz). Backups: `…dtb.bak.20261212-050949` and `…uboot.dtb.bak.20261212-070524`.
- Stock baseline for this lot: `/boot/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb` (md5 `a5e03533…`). The folder name uses `18-11`; the model says `2025-11-18`.

## DTB build (no cross-compiler on device)
- Prefer `make dtb` and `make check`; raw `cpp` + `dtc` commands are only a fallback.
- `gcc` and cross-gcc are absent. The build uses `cpp` + `dtc 1.7.2`:
  ```bash
  cpp -nostdinc -I src/vendor -I src/vendor/include -undef -D__DTS__ -x assembler-with-cpp \
      src/rk3326-r36s-v30-2603.dts -o /tmp/board.pre.dts
  dtc -I dts -O dtb -o /tmp/board.dtb /tmp/board.pre.dts
  dtc -I dtb -O dts -o /tmp/check.dts /tmp/board.dtb   # inspect/verify
  ```
- Vendor DTSI is pinned in `vendor.lock`; `bash scripts/fetch-vendor.sh` refetches it. Exact source: `djparentx/rg351-kernel-dArkOSen`, branch `rg351`. RE: `southoz/dArkOSRE-R36`. Images: `djparentx/dArkOSen-R36S`.
- `make patcher-dryrun` runs the official patcher on a temp copy. `CONFIRM=yes make install` backs up `/boot` first; without `CONFIRM` it is a dry run.
- U-Boot DTB is separate: `scripts/uboot-60hz.sh` then `CONFIRM=yes scripts/install-uboot.sh build/rg351mp-uboot-60hz.dtb`. It changes only panel timing.
- Validation helpers: `make validate`, `scripts/cold-boot-report.sh`, `scripts/suspend-report.sh`; raw logs live in `docs/validation/`.
- Use `/tmp/opencode` for scratch and decompiled files; it is the approved temp dir.

## Reference DTB map (avoid mixing them up)
- The archived reference DTBs were removed to keep the repo small. The stock V30 DTB remains the baseline and the only trusted reference.
- `rg351mp` timing is **not** a reference for this panel: it is 58 MHz / 78 Hz and caused the known display regression.
- Other boards/lots, clones, and ArkOS 2.0 packages must not be treated as this board's base.
- The true stock V30 (60 Hz, `use-ext-amplifier`, `uboot_mode`, bicolor LED) is the `/boot/dtb/r36s/...` file above.

## Non-obvious hardware facts
- Panel: NV3051D 640×480, 4-lane, reset GPIO112. Current active = **29 MHz / 60 Hz**. The previous active DTB was 58 MHz / 78 Hz (inherited from `rg351mp`). Use 60 Hz as the stable default; 78 Hz only with explicit validation.
- LED is **GPIO77** (sysfs: 1=red, 0=green; default green, red is user-selectable). GPIO17 is **not** an LED; the previous active DTB's `heartbeat` there was wrong. GPIO116 must stay unclaimed; driving it high mutes the speaker.
- A **separate red charge LED** lights automatically while the charger is connected. It is hardware-driven: no GPIO, no `/sys/class/leds` entry, and nothing in the DTB. GPIO11 is the `rk817_dc_det` input (active high while charging), not an LED; do not model it as one.
- The previous active DTB's `bat_low_gpio` wrongly pointed at **GPIO77** (same pin as the LED). Stock omits it.
- `vcc_ddr` readback of 500 mV is a DCDC3 feedback-mode artifact; never "fix" it from sysfs.
- Do not add `resets` to PVTM; the vendor DTSI never defined them.
- Both kernels are vendor 4.4, not mainline. Match `simple-panel-dsi`, `rockchip,rk817-codec`, `odroidgo3-joypad`, `rk817,battery`. `arkos4clone-led` and `rk817_fg` are **not present** in either `Image`.

## Compatibility contracts (easy to break)
- `model` becomes `/proc/cpuinfo Hardware`. RE's `r36_config.sh` matches it against `/boot/dtb/r36_devices.ini`. Prefer the stock model `R36S-V30 2025-11-18 2603`; a descriptive model can make RE fall back to `variant=unknown`.
- `/opt/system/Advanced/dArkOSen_dtb_patcher_v1.2.sh` rewrites `/boot/*linux.dtb` in place. Keep its anchors: `opp-1296000000` in `cpu0-opp-table`, `opp-520000000` in `gpu-opp-table`, `rockchip,max-volt`, `DCDC_REG2` `regulator-max-microvolt`, `compatible = "rk817,battery"` + `design_capacity`, and `button-adc-deadzone`. Test it on a copy first.
- Keep `chosen.bootargs` empty; each CFW's `boot.ini` supplies the cmdline.
- `boot.ini` is the DTB file-name contract: U-Boot loads the DTB by the exact
  name on its `load mmc ... ${dtb_loadaddr} <name>` line. Keep it
  `rk3326-r36s-linux.dtb`; `make bootini-check` and the `make install` preflight
  enforce it. Reference copy: `boot/boot.ini`. `rg351mp-uboot.dtb` is loaded by
  the bootloader itself, not from `boot.ini`.
- Audio: the vendor codec has no analog DAPM widgets. `simple-audio-card,routing` must be absent. Use `use-ext-amplifier`, `spk-mute-delay-ms`, and `volume-min-db`; do **not** add `spk-ctl-gpios` (GPIO116 high mutes the amp).
- U-Boot DTB is now 60 Hz (`scripts/uboot-60hz.sh` + `scripts/install-uboot.sh`). Keep it in sync with the kernel panel timing.

## Repo conventions
- New files go under `src/`, `build/`, `boot/`, `scripts/`, `docs/`, or `archive/docs/`; keep the root limited to `AGENTS.md`, `Makefile`, `README.md`, `.gitignore`, and `vendor.lock`.
- Use English for code, comments, docs, and commit messages. DTS nodes/properties are kebab-case; labels are snake_case.
- Use atomic conventional commits (`type(scope): imperative summary`, <72 chars). One hardware fix per commit; each commit must pass the compile check.
- `archive/docs/` is reference-only; do not edit or delete its files unless explicitly asked.

## Safety
- Back up every `/boot/*.dtb` (`.bak`) and keep a known-good DTB on the FAT partition before testing. A bad DTB can stop boot.
- Do not hand-edit a decompiled DTB and recompile as the primary workflow; phandles and raw arrays break. Author source, compile, then show `diff -u`.
- Don't change `vcc_ddr`, `vdd_arm` voltage, DDR timing, or PMIC rails without measurement or a stock reference.
- Re-verify GPIO ownership and regulator state from `debugfs` before acting; audit-doc claims are only as good as the runtime check.
- Battery gauge root cause is the vendor `rk817_battery.c` RG351P voltage hack
  (3300-3900 mV, `charge_counter=0`), not the DTB. This project does not modify
  `batteryplus`, LED scripts, or the kernel; calibration is dArkOSen-specific
  and out of scope.
- Do **not** apply `/opt/system/Advanced/OTG_fix.sh` on this V30: its
  `vcc_host`/GPIO15 and `rumble-gpio`/GPIO0 changes caused a boot failure. The
  validated DTB is `70cb8885` (source build `c2413bf6` differs only in the LED
  label); use the dArkOSen `wifi_disable.sh` / `toggle_wifi.sh` port switch for
  OTG instead.

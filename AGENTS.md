# AGENTS.md — R36S V30 (RK3326) DTB workspace

## What this workspace is
- Current state: git repo with `src/` (board DTS + pinned vendor DTSI), `build/` (generated DTBs), `scripts/`, `docs/`, and `archive/` (reference).
- Board DTS: `src/rk3326-r36s-v30-2603.dts`. Vendor source is pinned in `vendor.lock`.
- Goal: author/rebase a clean **vendor Linux 4.4** DTB for this board that works on both **dArkOSen** and **dArkOS RE**. The archived DTBs are fact sources and regression references, not a base to patch.
- Read first: `archive/docs/r36s-v30-hardware-reference.md` (rails/GPIO/panel) and `archive/docs/rk3326-r36s-v30-audit.md` (deep audit). The legacy docs are Indonesian; new docs must be English.

## This host IS the target device
- `uname -m` = `aarch64`, kernel `4.4.189`, `/proc/device-tree/model` = `Game Console R36S V30 (2025-11-18, PCB lot 2603)`.
- Runtime truth is available and preferred over prose: `/proc/device-tree`, `/sys/kernel/debug/{gpio,pinctrl,dri,regulator}`, `dmesg`, and passwordless `sudo -n`.
- Active DTB: `/boot/rk3326-r36s-linux.dtb` (md5 `e7b42a79…`). U-Boot DTB: `/boot/rg351mp-uboot.dtb` (md5 `ea8d84c1…`).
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
- Vendor DTSI is pinned in `vendor.lock`; `make vendor` refetches it. Exact source: `djparentx/rg351-kernel-dArkOSen`, branch `rg351`. RE: `southoz/dArkOSRE-R36`. Images: `djparentx/dArkOSen-R36S`.
- `make patcher-dryrun` runs the official patcher on a temp copy. `CONFIRM=yes make install` backs up `/boot` first; without `CONFIRM` it is a dry run.
- Use `/tmp/opencode` for scratch and decompiled files; it is the approved temp dir.

## Reference DTB map (avoid mixing them up)
- `archive/dtb/V30 …/dev (darkosen)/` = copy of the **currently active** DTB (has the known regressions).
- `archive/dtb/V30 …/manufacture (arkos 2.0)/` = ArkOS 2.0 package. Its `boot.ini` loads `rk3326-rg351mp-linux.dtb`, not a V30-specific DTB. `rg351mp-kernel.dtb` is byte-identical to the U-Boot DTB.
- `archive/dtb/others/another/` = other boards/lots. Do not treat any of them as this board's base.
- The true stock V30 (60 Hz, `use-ext-amplifier`, `uboot_mode`, bicolor LED) is the `/boot/dtb/r36s/...` file above, not `dev-archived`.

## Non-obvious hardware facts
- Panel: NV3051D 640×480, 4-lane, reset GPIO112. Stock 2603 = **29 MHz / 60 Hz**; active = **58 MHz / 78 Hz** (inherited from `rg351mp`). Use 60 Hz as the stable default; 78 Hz only with explicit validation.
- LED is **GPIO77** (sysfs: 1=red, 0=blue). GPIO17 is **not** an LED; the active DTB's `heartbeat` there is wrong. GPIO116 = speaker-amp enable (active-high).
- The active DTB's `bat_low_gpio` wrongly points at **GPIO77** (same pin as the LED). Stock omits it.
- `vcc_ddr` readback of 500 mV is a DCDC3 feedback-mode artifact; never "fix" it from sysfs.
- Do not add `resets` to PVTM; the vendor DTSI never defined them.
- Both kernels are vendor 4.4, not mainline. Match `simple-panel-dsi`, `rockchip,rk817-codec`, `odroidgo3-joypad`, `rk817,battery`. `arkos4clone-led` and `rk817_fg` are **not present** in either `Image`.

## Compatibility contracts (easy to break)
- `model` becomes `/proc/cpuinfo Hardware`. RE's `r36_config.sh` matches it against `/boot/dtb/r36_devices.ini`. Prefer the stock model `R36S-V30 2025-11-18 2603`; a descriptive model can make RE fall back to `variant=unknown`.
- `/opt/system/Advanced/dArkOSen_dtb_patcher_v1.2.sh` rewrites `/boot/*linux.dtb` in place. Keep its anchors: `opp-1296000000` in `cpu0-opp-table`, `opp-520000000` in `gpu-opp-table`, `rockchip,max-volt`, `DCDC_REG2` `regulator-max-microvolt`, `compatible = "rk817,battery"` + `design_capacity`, and `button-adc-deadzone`. Test it on a copy first.
- Keep `chosen.bootargs` empty; each CFW's `boot.ini` supplies the cmdline.
- Audio: the vendor codec has no analog DAPM widgets. `simple-audio-card,routing` must be absent. Use `use-ext-amplifier`, `spk-mute-delay-ms`, and `spk-ctl-gpios` (GPIO116).
- U-Boot DTB is currently 78 Hz. If the kernel DTB is 60 Hz, expect a mode switch unless the U-Boot DTB is rebuilt too.

## Repo conventions
- New files go under `src/`, `build/`, `scripts/`, `docs/`, or `archive/`; keep the root limited to `AGENTS.md`, `Makefile`, `README.md`, `.gitignore`, and `vendor.lock`.
- Use English for code, comments, docs, and commit messages. DTS nodes/properties are kebab-case; labels are snake_case.
- Use atomic conventional commits (`type(scope): imperative summary`, <72 chars). One hardware fix per commit; each commit must pass the compile check.
- `archive/` is reference-only; do not edit or delete its files unless explicitly asked.

## Safety
- Back up every `/boot/*.dtb` (`.bak`) and keep a known-good DTB on the FAT partition before testing. A bad DTB can stop boot.
- Do not hand-edit a decompiled DTB and recompile as the primary workflow; phandles and raw arrays break. Author source, compile, then show `diff -u`.
- Don't change `vcc_ddr`, `vdd_arm` voltage, DDR timing, or PMIC rails without measurement or a stock reference.
- Re-verify GPIO ownership and regulator state from `debugfs` before acting; audit-doc claims are only as good as the runtime check.

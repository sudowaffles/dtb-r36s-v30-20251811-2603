# Building and Installing

This project builds a vendor Linux 4.4 device tree on the device itself. No cross-compiler is required: `cpp` preprocesses the source and `dtc` compiles it.

## Prerequisites

| Tool | Purpose | Tested version |
|---|---|---|
| `make` | build driver | any GNU make |
| `cpp` | preprocess DTS includes | host GCC preprocessor |
| `dtc` | compile DTB | 1.7.2 |
| `curl` | fetch the pinned vendor tree | any recent |
| `bash` | scripts | — |

On Debian or Ubuntu:

```bash
sudo apt install device-tree-compiler make curl
```

The device has no `gcc` or cross-gcc. Do not try to compile the kernel; only the DTB is built here.

## Repository layout

```text
src/rk3326-r36s-v30-2603.dts   board source
src/vendor/                    pinned vendor DTSI and headers
boot/boot.ini                  reference boot.ini (file-name contract)
build/                         generated files (ignored by git)
scripts/                       fetch, check, diff, install, validation
docs/                          English documentation
archive/docs/                  legacy Indonesian audit docs (read-only)
vendor.lock                    pinned upstream commit and file list
```

## Fetch the vendor tree

The vendor DTSI files are pinned in `vendor.lock`:

```text
repo = djparentx/rg351-kernel-dArkOSen
ref  = rg351
commit = 7b7a28c558187315a0f73a96dd415f59a2d899a4
```

If `src/vendor/` is missing or you want to restore the pinned copy:

```bash
bash scripts/fetch-vendor.sh
```

There is no `make vendor` target. The script fetches exactly the files listed in `vendor.lock`; it does not track a branch.

## Build

```bash
make dtb
```

This produces:

```text
build/rk3326-r36s-v30-2603.pre.dts
build/rk3326-r36s-linux.dtb
```

The preprocessed DTS is kept so you can inspect the expanded source. The DTB is not committed (`.gitignore` ignores `build/*` except `.gitkeep`). The Makefile tracks the pinned vendor DTSI files and their headers, so a change under `src/vendor/` triggers a rebuild.

Equivalent raw commands, if `make` is unavailable:

```bash
tmp="$(mktemp -d)"

cpp -nostdinc -I src/vendor -I src/vendor/include -undef -D__DTS__ \
    -x assembler-with-cpp src/rk3326-r36s-v30-2603.dts \
    -o "$tmp/board.pre.dts"

dtc -I dts -O dtb -o "$tmp/board.dtb" "$tmp/board.pre.dts"

dtc -I dtb -O dts -o "$tmp/check.dts" "$tmp/board.dtb"
```

Remove the temporary directory with `rm -rf "$tmp"` when you are done.

Do not hand-edit a decompiled DTB and recompile it as the primary workflow. Phandles and raw arrays break. Author the source, compile, then compare with `diff -u`.

## Check the contract

```bash
make check
```

`scripts/check.sh` decompiles the DTB and asserts the release contract. The decompiled copy and `dtc` stderr go to `$TMPDIR` (default `/tmp`) and are removed on exit, so `build/` keeps only the preprocessed DTS and the DTB. It currently checks, among other things:

- model string and root compatible
- `simple-panel-dsi`, 29 MHz panel clock, panel reset GPIO
- absent `elida,kd35t133`
- 3300 mV battery cutoff and 3380 mAh design capacity
- joypad deadzone 384
- `uboot_mode` on the SD regulators
- `use-ext-amplifier`, 50 ms mute delay, `volume-min-db = 32`
- absent `spk-ctl-gpios`, absent `simple-audio-card,routing`
- absent GPIO17 heartbeat and GPIO77 `bat_low_gpio`
- patcher anchors `opp-1296000000`, `opp-520000000`, `rockchip,max-volt`, `DCDC_REG2`
- battery node present
- 763-word panel init sequence

A build that fails `make check` should not be published.

## Compare with a reference DTB

```bash
make diff REF="/boot/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb"
```

`scripts/diff.sh` normalizes phandles before diffing, so a clean result is meaningful even when node ordering changed.

## Test the official patcher

```bash
make patcher-dryrun
```

This copies the DTB to a temporary directory, rewrites the patcher's `SRC_DIR` and `TARGET`, and runs `/opt/system/Advanced/dArkOSen_dtb_patcher_v1.2.sh` against the copy. `/boot` is never touched.

Expected result: all seven anchors are applied and the script prints `patcher dry-run passed`. The `dtc` warnings during the run come from the patcher recompiling the vendor tree; they are pre-existing style/unit-address nits.

Keep these anchors intact or the patcher will silently skip changes:

| Anchor | Used for |
|---|---|
| `opp-1296000000` | CPU OPP insert |
| `opp-520000000` | GPU OPP insert |
| `rockchip,max-volt` | CPU voltage ceiling |
| `DCDC_REG2` max microvolt | CPU rail ceiling |
| `compatible = "rk817,battery"` + `design_capacity` | Battery calibration |
| `button-adc-deadzone` | Deadzone check |

## Install the kernel DTB

```bash
make install            # dry run
CONFIRM=yes make install
```

`scripts/install.sh`:

1. Runs the `boot.ini` preflight (`scripts/check-bootini.sh`) unless `FORCE=yes`.
2. Writes a timestamped backup next to the target.
3. Copies the DTB to `/boot/rk3326-r36s-linux.dtb`.
4. Runs `sync`.

The target name is fixed. If your image loads a different kernel DTB name, keep this DTB named `rk3326-r36s-linux.dtb` and fix the `boot.ini` load line to match it, or adjust the install target deliberately. `FORCE=yes` only skips the preflight; it does not change the destination name.

Useful overrides:

```bash
FORCE=yes make install          # skip the boot.ini preflight
CONFIRM=yes make install        # actually write
```

A dry run prints the backup path and the MD5 that would be installed.

## U-Boot DTB

The kernel DTB and the U-Boot DTB are separate. The U-Boot file controls the boot logo timing.

```bash
scripts/uboot-60hz.sh
CONFIRM=yes scripts/install-uboot.sh
```

- `uboot-60hz.sh` copies the shipped U-Boot DTB, changes only the panel timing properties (clock, porches, sync lengths, and pixel clock polarity), and writes `build/rg351mp-uboot.dtb`. The init sequence, phandles, backlight, and regulators are untouched.
- `install-uboot.sh` backs up `/boot/rg351mp-uboot.dtb` and writes the new file.
- The card file must keep the name `rg351mp-uboot.dtb`.

The validated setup uses both DTBs with the same 29 MHz timing, so the boot logo does not switch mode when Linux starts.

## Install the reference boot.ini

> [!WARNING]
> `boot/boot.ini` is validated for the dArkOSen image, where the root is `/dev/mmcblk0p2`. If your image uses a UUID, a different partition, or a different cmdline, keep your own `boot.ini`. Installing this file blindly can stop the boot.

Only when the `root=` line matches your image:

```bash
CONFIRM=yes make install-bootini
```

The installer writes a timestamped backup of `/boot/boot.ini` (if it exists) and prints the new MD5. After installing, confirm the load line still names the installed DTB:

```bash
make bootini-check
```

## Runtime validation

Read-only checks:

```bash
make validate
```

This calls `scripts/validate-runtime.sh` and inspects display, regulators, GPIO, audio, storage, and battery state. It requires passwordless `sudo -n`.

Test-only helpers under `scripts/` may modify the running OS. Do not ship them or run them on a production device without a backup:

- `cold-boot-log.sh`, its service, installer, remover, and `cold-boot-report.sh`
- `suspend-matrix.sh`, `suspend-report.sh`
- `otg-host-test.sh`, `otg-gadget-test.sh`

Raw logs from the release validation are archived in `docs/validation/`. The validation report is `docs/qa-report-r36s-v30.md`.

## Making a change

1. Edit `src/rk3326-r36s-v30-2603.dts` (and only the vendor files if the pin really changed).
2. Run `make check`. It must pass.
3. Run `make patcher-dryrun` if you touched CPU/GPU OPPs, regulators, battery, or the joypad deadzone.
4. Install on a test card, not your only card.
5. Use one hardware fix per commit.
6. Use a conventional commit: `type(scope): imperative summary`, under 72 characters.
7. Write code, comments, docs, and commit messages in English.

Read `AGENTS.md` before changing the DTS. It documents the compatibility contracts and the safety rules.

## Build troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `src/vendor/rk3326.dtsi: No such file` | vendor tree missing | `bash scripts/fetch-vendor.sh` |
| `dtc: command not found` | missing tool | install `device-tree-compiler` |
| `cpp: command not found` | no C preprocessor | install `gcc` or `cpp` |
| `make check` fails on a property | contract drift | read the failing line; do not weaken the check to pass |
| Patcher dry-run fails | an anchor was renamed or removed | restore the anchor or update the patcher compatibility intentionally |
| `make install` fails the boot.ini preflight | load line and target name differ | keep `rk3326-r36s-linux.dtb`, or fix the load line |
| `make validate` fails on `sudo` | no passwordless sudo | run as root or configure `sudo -n` |

## Reproducibility

The release validation compared the deployed files with the repository artifacts:

| Artifact | MD5 |
|---|---|
| `build/rk3326-r36s-linux.dtb` | `c2413bf62ee5994c6acc16451f279b70` |
| `build/rg351mp-uboot.dtb` | `37f12e8af0c3648ea6133d1601d53875` |

A rebuild with the pinned vendor tree and `dtc 1.7.2` should reproduce the same DTB content. The deployed files were byte-identical to the repository artifacts. A different `dtc` version may reorder or re-encode properties and change the hash without changing behaviour; compare with `make diff` rather than relying on the hash alone.

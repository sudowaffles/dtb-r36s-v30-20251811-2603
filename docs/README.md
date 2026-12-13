# Documentation

Start with the main [README](../README.md) for installation. This folder holds the detailed material.

## Documents

| Document | What it covers |
|---|---|
| [hardware-reference.md](hardware-reference.md) | Full board reference: boot contract, power rails, panel, GPIO, audio, storage, battery, LEDs, input, suspend, compatibility contracts |
| [troubleshooting.md](troubleshooting.md) | Symptoms, recovery, file-transfer issues, and what not to do |
| [building.md](building.md) | Toolchain-free build, checks, patcher dry-run, installation, U-Boot, validation |
| [release-notes-v1.0.md](release-notes-v1.0.md) | Artifact hashes, changes, validation summary, known limitations, upgrade and rollback |
| [qa-report-r36s-v30.md](qa-report-r36s-v30.md) | Validation report with the full check matrix |
| [validation-2026-12-12.md](validation-2026-12-12.md) | Dated validation report: cold boot, suspend, audio, LED, input, and OTG evidence |
| [battery-gauge.md](battery-gauge.md) | Why the battery percentage jumps, with driver evidence |

## Document map

- **Release facts:** `release-notes-v1.0.md`
- **Board facts:** `hardware-reference.md`
- **Test evidence:** `qa-report-r36s-v30.md`, `validation-2026-12-12.md`, and `docs/validation/*.log`
- **Battery limitation:** `battery-gauge.md`
- **Build instructions:** `building.md`

The detailed pages expand on the summary in the main README.

## Images

`docs/images/` holds board photographs. The files are named `board-<revision>-<lot>` so photos of other lots are not mixed up:

- `board-v30-20251118-2603.jpeg` — top side of the V30 board, PCB lot 2603

## Archive

`archive/docs/` contains the original Indonesian audit and hardware reference:

- `archive/docs/r36s-v30-hardware-reference.md`
- `archive/docs/rk3326-r36s-v30-audit.md`
- `archive/docs/laporan-audit-dtb-r36s-v30.md`

They are kept for historical reference and are not maintained.

## Validation logs

`docs/validation/` contains raw logs from validation runs:

- cold-boot matrices
- suspend matrices
- validation session log
- OTG host and gadget attempts

The logging service used to collect cold-boot data was development tooling and was removed after validation. Scripts that can modify the running OS are listed in `scripts/README.md`.

# Documentation Index

Start with the main [README](../README.md) for installation. This folder holds the detailed engineering material.

## Read in this order

| Document | What it covers |
|---|---|
| [hardware-reference.md](hardware-reference.md) | Full board reference: boot contract, power rails, panel, GPIO, audio, storage, battery, LEDs, input, suspend, compatibility contracts |
| [troubleshooting.md](troubleshooting.md) | Symptoms, recovery, file-transfer issues, and what not to do |
| [building.md](building.md) | Toolchain-free build, checks, patcher dry-run, installation, U-Boot, validation |
| [release-notes-v1.0.md](release-notes-v1.0.md) | Artifact hashes, changes, validation summary, known issues, upgrade and rollback |
| [qa-report-r36s-v30.md](qa-report-r36s-v30.md) | Final QA sign-off with the full check matrix |
| [validation-2026-12-12.md](validation-2026-12-12.md) | Cold boot, suspend, audio, LED, input, and OTG evidence |
| [battery-gauge.md](battery-gauge.md) | Why the battery percentage jumps, with driver evidence |
| [hardware-notes.md](hardware-notes.md) | Short fact sheet used during development |

## Canonical sources

- **Release facts:** `release-notes-v1.0.md`
- **Board facts:** `hardware-reference.md`
- **Validation evidence:** `qa-report-r36s-v30.md` and `docs/validation/*.log`
- **Battery limitation:** `battery-gauge.md`
- **Build instructions:** `building.md`

The main `README.md` is the user-facing summary. If a detail here contradicts the README, treat the deeper document as authoritative and fix the README.

## Archive (read-only)

`archive/docs/` contains the original Indonesian audit and hardware reference:

- `archive/docs/r36s-v30-hardware-reference.md`
- `archive/docs/rk3326-r36s-v30-audit.md`
- `archive/docs/laporan-audit-dtb-r36s-v30.md`

They are kept for provenance and regression comparison. Do not edit or delete them. The English documents above supersede them for day-to-day use.

## Validation logs

`docs/validation/` contains raw logs from the release validation:

- cold-boot matrices
- suspend matrices
- QA session log
- OTG host and gadget attempts

The logging service used to collect cold-boot data was test-only and was removed after validation. Scripts that can modify the running OS are listed in `scripts/README.md`.

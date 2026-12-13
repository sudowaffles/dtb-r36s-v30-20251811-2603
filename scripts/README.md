# Scripts

## DTB build and validation

- `fetch-vendor.sh` - fetch the pinned vendor DTSI subset.
- `check.sh` - compile/decompile and assert the DTB contract.
- `diff.sh` - compare two DTBs with phandles normalized.
- `patcher-dryrun.sh` - run the official patcher on a temporary copy.
- `install.sh` / `install-uboot.sh` - install with backup and `CONFIRM=yes`.
- `install-bootini.sh` - install `boot/boot.ini` with a timestamped backup.
- `lib-install.sh` - internal helper sourced by the installers; not run directly.
- `uboot-60hz.sh` - convert the U-Boot panel timing to 60 Hz.
- `check-bootini.sh` - verify `boot.ini` loads the installed DTB name.
- `validate-runtime.sh` - read-only runtime checks.

## Test-only, not part of the DTB release

These may modify the running OS when invoked. Do not ship them or run them on
a production device without a backup.

- `cold-boot-log.sh`, `cold-boot-log.service`,
  `install-cold-boot-log.sh`, `remove-cold-boot-log.sh`,
  `cold-boot-report.sh` - temporary boot logging service.
- `suspend-matrix.sh`, `suspend-report.sh` - RTC-wake suspend cycles.
- `otg-host-test.sh` - WiFi-off / OTG-host flash-drive test.
- `otg-gadget-test.sh` - USB mass-storage gadget test.

The project itself is DTB-only. It does not modify dArkOSen components such as
`batteryplus`, the LED scripts, or the kernel.

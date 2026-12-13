#!/usr/bin/env bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib-install.sh
. "${here}/lib-install.sh"

dtb="${1:-build/rg351mp-uboot-60hz.dtb}"
target="/boot/rg351mp-uboot.dtb"

SCRIPT_PATH="${here}/$(basename "$0")"
ORIG_ARGS=("$@")

install_file "${dtb}" "${target}" \
	"reboot to verify the U-Boot logo at 60 Hz"

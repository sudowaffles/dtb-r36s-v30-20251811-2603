#!/usr/bin/env bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib-install.sh
. "${here}/lib-install.sh"

dtb="${1:?usage: install.sh <dtb>}"
target="/boot/rk3326-r36s-linux.dtb"

SCRIPT_PATH="${here}/$(basename "$0")"
ORIG_ARGS=("$@")

[ -f "${dtb}" ] || die "missing: ${dtb}"
[ -f "${target}" ] || die "missing target: ${target}"

if [ "${FORCE:-no}" != "yes" ]; then
	"${here}/check-bootini.sh" /boot/boot.ini "$(basename "${target}")"
else
	echo "warning: skipping boot.ini preflight (FORCE=yes)"
fi

install_file "${dtb}" "${target}" \
	"reboot to test; keep the FAT partition readable for recovery" no

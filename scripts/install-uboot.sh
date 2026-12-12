#!/usr/bin/env bash
set -euo pipefail

dtb="${1:-build/rg351mp-uboot-60hz.dtb}"
target="/boot/rg351mp-uboot.dtb"
stamp="$(date +%Y%m%d-%H%M%S)"

[ -f "${dtb}" ] || { echo "missing: ${dtb}" >&2; exit 1; }
[ -f "${target}" ] || { echo "missing target: ${target}" >&2; exit 1; }

if [ "${CONFIRM:-no}" != "yes" ]; then
	echo "dry run: not writing to ${target}"
	echo "would back up to ${target}.bak.${stamp}"
	echo "would copy $(md5sum "${dtb}" | cut -d' ' -f1)  ${dtb} -> ${target}"
	echo "re-run with CONFIRM=yes to install"
	exit 0
fi

if [ "$(id -u)" -ne 0 ]; then
	exec sudo -n CONFIRM=yes "$0" "$@"
fi

cp "${target}" "${target}.bak.${stamp}"
cp "${dtb}" "${target}"
sync

echo "installed ${target}"
echo "backup   ${target}.bak.${stamp}"
md5sum "${target}" "${target}.bak.${stamp}"
echo "reboot to verify the U-Boot logo at 60 Hz"

#!/usr/bin/env bash
set -euo pipefail

dtb="${1:?usage: install.sh <dtb>}"
target="/boot/rk3326-r36s-linux.dtb"
stamp="$(date +%Y%m%d-%H%M%S)"

[ -f "${dtb}" ] || { echo "missing: ${dtb}" >&2; exit 1; }
[ -f "${target}" ] || { echo "missing target: ${target}" >&2; exit 1; }

check="$(cd "$(dirname "$0")" && pwd)/check-bootini.sh"
if [ "${FORCE:-no}" != "yes" ]; then
	"${check}" /boot/boot.ini "$(basename "${target}")"
else
	echo "warning: skipping boot.ini preflight (FORCE=yes)"
fi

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
echo "reboot to test; keep the FAT partition readable for recovery"

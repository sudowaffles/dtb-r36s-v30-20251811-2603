#!/usr/bin/env bash
# Install the reference boot.ini with a timestamped backup.
#
# Only run this when you know the root= line matches your image. The shipped
# file is validated for the dArkOSen image on /dev/mmcblk0p2.
#
# usage: install-bootini.sh [source-boot.ini]
set -euo pipefail

src="${1:-boot/boot.ini}"
target="/boot/boot.ini"
stamp="$(date +%Y%m%d-%H%M%S)"

[ -f "${src}" ] || { echo "missing: ${src}" >&2; exit 1; }

if [ "${CONFIRM:-no}" != "yes" ]; then
	echo "dry run: not writing to ${target}"
	[ -f "${target}" ] && echo "would back up to ${target}.bak.${stamp}"
	echo "would copy $(md5sum "${src}" | cut -d' ' -f1)  ${src} -> ${target}"
	echo "re-run with CONFIRM=yes to install"
	exit 0
fi

if [ "$(id -u)" -ne 0 ]; then
	exec sudo -n CONFIRM=yes "$0" "$@"
fi

if [ -f "${target}" ]; then
	cp "${target}" "${target}.bak.${stamp}"
fi
cp "${src}" "${target}"
sync

echo "installed ${target}"
[ -f "${target}.bak.${stamp}" ] && echo "backup   ${target}.bak.${stamp}"
md5sum "${target}"
echo "verify the load line matches the installed DTB; a wrong name can stop boot"

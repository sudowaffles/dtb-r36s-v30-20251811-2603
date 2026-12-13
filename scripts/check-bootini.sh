#!/usr/bin/env bash
# Verify that boot.ini loads the expected kernel DTB by name.
#
# U-Boot loads the DTB with the exact file name written on the load line.
# If the name is missing the device stops at U-Boot; if it is wrong the device
# boots a different DTB. This check makes that contract explicit.
#
# usage: check-bootini.sh [boot.ini] [expected-dtb-name]
set -euo pipefail

bootini="${1:-/boot/boot.ini}"
expect="${2:-rk3326-r36s-linux.dtb}"
bootdir="$(dirname "${bootini}")"

[ -f "${bootini}" ] || {
	echo "FAIL: ${bootini} not found" >&2
	echo "      pass FORCE=yes only if this image uses a different bootloader." >&2
	exit 1
}

mapfile -t loads < <(
	grep -nE '^[[:space:]]*load[[:space:]]+mmc[[:space:]]+[^[:space:]]+[[:space:]]+\$\{dtb_loadaddr\}[[:space:]]+' \
		"${bootini}" || true
)

if [ "${#loads[@]}" -eq 0 ]; then
	echo "FAIL: no 'load mmc ... \${dtb_loadaddr} <name>.dtb' line in ${bootini}" >&2
	echo "      without it the kernel DTB is never loaded." >&2
	exit 1
fi

if [ "${#loads[@]}" -gt 1 ]; then
	echo "FAIL: ${bootini} has ${#loads[@]} DTB load lines:" >&2
	printf '      %s\n' "${loads[@]}" >&2
	echo "      keep exactly one so the booted DTB is unambiguous." >&2
	exit 1
fi

line="${loads[0]}"
name="$(sed -E 's/.*\$\{dtb_loadaddr\}[[:space:]]+([^[:space:]]+).*/\1/' <<<"${line}")"
lineno="${line%%:*}"

if [ "${name}" != "${expect}" ]; then
	echo "FAIL: ${bootini}:${lineno} loads '${name}', expected '${expect}'" >&2
	echo "      U-Boot reads the DTB by file name; a mismatch boots the wrong" >&2
	echo "      DTB or fails to boot if the file does not exist." >&2
	echo "      Fix the load line so it matches the installed DTB, or install" >&2
	echo "      the DTB under the name this boot.ini already uses." >&2
	exit 1
fi

echo "ok   ${bootini}:${lineno} loads ${name}"

if [ -f "${bootdir}/Image" ] || [ "${bootdir}" = "/boot" ]; then
	if [ ! -f "${bootdir}/${name}" ]; then
		echo "FAIL: ${bootini}:${lineno} loads '${name}' but ${bootdir}/${name} is missing" >&2
		echo "      U-Boot will stop at the load step." >&2
		exit 1
	fi
	echo "ok   ${bootdir}/${name} exists"
else
	echo "note: ${bootdir} is not a boot partition; DTB existence not checked"
fi

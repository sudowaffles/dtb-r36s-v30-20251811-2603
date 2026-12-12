#!/usr/bin/env bash
# Convert the shipped U-Boot DTB panel timing from 78 Hz to 60 Hz.
# Only the timing properties are changed; phandles and all other nodes are kept.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
src="${1:-/boot/rg351mp-uboot.dtb}"
out="${2:-${root}/build/rg351mp-uboot-60hz.dtb}"
node="/dsi@ff450000/panel@0/display-timings/60Hz"

[ -f "${src}" ] || { echo "missing input: ${src}" >&2; exit 1; }
mkdir -p "$(dirname "${out}")"
cp "${src}" "${out}"

set_int() { fdtput -t i "${out}" "${node}" "$1" "$2"; }
set_int clock-frequency 29000000
set_int hfront-porch 46
set_int hsync-len 2
set_int hback-porch 44
set_int vfront-porch 165
set_int vsync-len 2
set_int vback-porch 14
set_int pixelclk-active 1

for pair in \
	"clock-frequency 29000000" \
	"hfront-porch 46" \
	"hsync-len 2" \
	"hback-porch 44" \
	"vfront-porch 165" \
	"vsync-len 2" \
	"vback-porch 14" \
	"pixelclk-active 1"
do
	set -- ${pair}
	got="$(fdtget -t i "${out}" "${node}" "$1")"
	[ "${got}" = "$2" ] || { echo "verify failed: $1=${got} (want $2)" >&2; exit 1; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
dtc -I dtb -O dts -o "${tmp}/src.dts" "${src}" 2>/dev/null
dtc -I dtb -O dts -o "${tmp}/out.dts" "${out}" 2>/dev/null
echo "=== timing diff ==="
diff -u "${tmp}/src.dts" "${tmp}/out.dts" || true

echo "=== result ==="
ls -l "${out}"
md5sum "${out}"
echo "install with: CONFIRM=yes scripts/install-uboot.sh ${out}"

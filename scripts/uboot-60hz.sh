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

timings=(
	"clock-frequency 29000000"
	"hfront-porch 46"
	"hsync-len 2"
	"hback-porch 44"
	"vfront-porch 165"
	"vsync-len 2"
	"vback-porch 14"
	"pixelclk-active 1"
)

for pair in "${timings[@]}"; do
	read -r prop want <<<"${pair}"
	fdtput -t i "${out}" "${node}" "${prop}" "${want}"
	got="$(fdtget -t i "${out}" "${node}" "${prop}")"
	[ "${got}" = "${want}" ] || {
		echo "verify failed: ${prop}=${got} (want ${want})" >&2
		exit 1
	}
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

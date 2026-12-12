#!/usr/bin/env bash
set -euo pipefail

dtb="${1:?usage: patcher-dryrun.sh <dtb>}"
patcher="/opt/system/Advanced/dArkOSen_dtb_patcher_v1.2.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

[ -f "${patcher}" ] || { echo "patcher not found: ${patcher}" >&2; exit 1; }

cp "${dtb}" "${tmp}/rk3326-r36s-linux.dtb"
cp "${patcher}" "${tmp}/patcher.sh"
sed -i \
	-e "s#^SRC_DIR=\"/boot\"#SRC_DIR=\"${tmp}\"#" \
	-e "s#^TARGET=\"/boot/rk3326-r36s-linux.dtb\"#TARGET=\"${tmp}/rk3326-r36s-linux.dtb\"#" \
	"${tmp}/patcher.sh"
chmod +x "${tmp}/patcher.sh"

echo "running official patcher on a copy in ${tmp}"
"${tmp}/patcher.sh" >/dev/null

out="${tmp}/patched.dts"
dtc -I dtb -O dts -o "${out}" "${tmp}/rk3326-r36s-linux.dtb" 2>/dev/null

fail=0
check() { if grep -qF "$2" "${out}"; then echo "  ok   $1"; else echo "  FAIL $1" >&2; fail=1; fi; }
check "cpu OPP 1368 inserted" 'opp-1368000000 {'
check "cpu OPP 1512 inserted" 'opp-1512000000 {'
check "gpu OPP 600 inserted" 'opp-600000000 {'
check "cpu max-volt raised to 1.4 V" 'rockchip,max-volt = <0x155cc0>;'
check "DCDC_REG2 raised to 1.4 V" 'regulator-max-microvolt = <0x155cc0>;'
check "deadzone remains 384" 'button-adc-deadzone = <0x180>;'
if grep -qE 'design_capacity = <(0xc44|3140)>;' "${out}"; then
	echo "  ok   battery calibration applied"
else
	echo "  FAIL battery calibration applied" >&2
	fail=1
fi

if [ "${fail}" -ne 0 ]; then
	echo "patcher dry-run failed" >&2
	exit 1
fi
echo "patcher dry-run passed"

#!/usr/bin/env bash
set -euo pipefail

dtb="${1:?usage: check.sh <dtb>}"

tmpdir="${TMPDIR:-/tmp/opencode}"
mkdir -p "${tmpdir}"
out="$(mktemp "${tmpdir}/check-XXXXXX.dts")"
err="${out}.err"
trap 'rm -f "${out}" "${err}"' EXIT

dtc -I dtb -O dts -o "${out}" "${dtb}" 2>"${err}"
if grep -q 'FATAL ERROR' "${err}"; then
	cat "${err}" >&2
	exit 1
fi

fail=0
ok()   { printf '  ok   %s\n' "$1"; }
bad()  { printf '  FAIL %s\n' "$1" >&2; fail=1; }
has()  { if grep -qF "$2" "$out"; then ok "$1"; else bad "$1"; fi; }
hasnt(){ if grep -qF "$2" "$out"; then bad "$1"; else ok "$1"; fi; }

echo "checking ${dtb}"

has "model is R36S-V30 2025-11-18 2603" 'model = "R36S-V30 2025-11-18 2603";'
has "root compatible is rk3326-r36s-linux" 'compatible = "rockchip,rk3326-r36s-linux", "rockchip,rk3326";'
has "panel uses simple-panel-dsi" 'compatible = "simple-panel-dsi";'
hasnt "panel does not claim elida,kd35t133" 'elida,kd35t133'
has "panel clock is 29 MHz" 'clock-frequency = <0x1ba8140>;'
has "panel reset gpio present" 'reset-gpios = <'
has "battery cutoff is 3300 mV" 'power_off_thresd = <0xce4>;'
has "battery capacity is 3380 mAh" 'design_capacity = <0xd34>;'
has "joypad deadzone is 384" 'button-adc-deadzone = <0x180>;'
has "sd regulators use uboot_mode" 'uboot_mode;'
has "speaker amp uses use-ext-amplifier" 'use-ext-amplifier;'
has "speaker amp uses stock volume-min-db" 'volume-min-db = <0x20>;'
has "speaker mute delay is 50 ms" 'spk-mute-delay-ms = <0x32>;'
hasnt "gpio116 spk-ctl is not forced" 'spk-ctl-gpios'
hasnt "audio routing is removed" 'simple-audio-card,routing'
hasnt "gpio17 heartbeat is removed" 'heartbeat'
hasnt "gpio77 bat_low is removed" 'bat_low_gpio'
has "cpu OPP 1296 anchor present" 'opp-1296000000 {'
has "gpu OPP 520 anchor present" 'opp-520000000 {'
has "cpu max-volt present" 'rockchip,max-volt = <'
has "DCDC_REG2 present" 'DCDC_REG2 {'
has "battery node present" 'compatible = "rk817,battery";'

python3 - "${out}" <<'PY'
import re, sys
t = open(sys.argv[1], encoding='utf-8', errors='replace').read()
m = re.search(r'panel-init-sequence = \[([^\]]*)\]', t, re.S)
n = len(m.group(1).split()) if m else 0
print(f"  {'ok  ' if n == 763 else 'FAIL'} panel init sequence length is 763 (got {n})")
sys.exit(0 if n == 763 else 1)
PY
rc=$?
[ "${rc}" -eq 0 ] || fail=1

if [ "${fail}" -ne 0 ]; then
	echo "check failed" >&2
	exit 1
fi
echo "check passed"

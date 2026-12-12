#!/usr/bin/env bash
set -euo pipefail

section() { printf '\n== %s ==\n' "$1"; }

section "identity"
cat /proc/device-tree/model; echo
tr '\0' '\n' < /proc/device-tree/compatible
md5sum /boot/rk3326-r36s-linux.dtb /boot/rg351mp-uboot.dtb 2>/dev/null || true

section "display"
cat /sys/class/drm/card0-DSI-1/modes 2>/dev/null || true
sudo -n cat /sys/kernel/debug/dri/0/summary 2>/dev/null | grep -E 'Display mode|clk\[|H:|V:' || true

section "gpio ownership"
sudo -n grep -E 'gpio-(3|11|17|77|86|112|116) ' /sys/kernel/debug/gpio 2>/dev/null || true

section "regulators"
sudo -n grep -E 'vccio_sd|vcc_sd|vcc_lcd|vcc_backlight|vdd_arm|vcc_ddr' \
	/sys/kernel/debug/regulator/regulator_summary 2>/dev/null || true

section "sd"
sudo -n cat /sys/kernel/debug/mmc0/ios 2>/dev/null | grep -E 'clock:|bus width|timing spec|signal voltage' || true

section "audio"
sudo -n dmesg 2>/dev/null | grep -iE 'Failed to add route|spk-ctl|hp-ctl' | tail -10 || true
amixer -c 0 cget numid=1 2>/dev/null | grep -E 'name=|values=' || true
amixer -c 0 cget numid=2 2>/dev/null | grep -E 'name=|values=' || true

section "cpu/thermal"
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq 2>/dev/null || true
cat /sys/class/thermal/thermal_zone*/type /sys/class/thermal/thermal_zone*/temp 2>/dev/null || true

section "wifi"
lsusb 2>/dev/null | grep -iE 'realtek|802.11' || true

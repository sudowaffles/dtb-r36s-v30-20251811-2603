#!/usr/bin/env bash
# Records one line-group per boot for the R36S cold-boot matrix.
set +e

log="/boot/cold-boot-matrix.log"
ts="$(date -Is)"
boot_id="$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
uptime_s="$(cut -d. -f1 /proc/uptime 2>/dev/null)"
model="$(tr -d '\0' < /proc/device-tree/model 2>/dev/null)"
dtb_md5="$(md5sum /boot/rk3326-r36s-linux.dtb 2>/dev/null | awk '{print $1}')"
mode="$(head -1 /sys/class/drm/card0-DSI-1/modes 2>/dev/null)"
dri="$(grep -E 'Display mode|clk\[' /sys/kernel/debug/dri/0/summary 2>/dev/null | tr '\n' ';')"
mmc0="$(grep -E 'clock:|bus width|timing spec|signal voltage' /sys/kernel/debug/mmc0/ios 2>/dev/null | tr '\n' ';')"
battery="$(grep -E 'POWER_SUPPLY_(STATUS|VOLTAGE_NOW|CAPACITY)' /sys/class/power_supply/battery/uevent 2>/dev/null | tr '\n' ';')"
gpu="$(cat /sys/class/devfreq/ff400000.gpu/cur_freq 2>/dev/null)"
wifi="$(ip -br link show wlan0 2>/dev/null | tr -s ' ' ' ')"
errors="$(dmesg 2>/dev/null | grep -iE 'underflow|Failed to add route|probe failed|I/O error|mmc.*error|panel.*fail|dsi.*fail' | grep -viE 'lookup for GPIO|enable-gpio|wp-gpio|hp-ctl|deferred|failed to get power regulator' | tail -5 | tr '\n' '|')"

{
	echo "=== boot ${ts} ==="
	echo "boot_id=${boot_id} uptime_s=${uptime_s} model=${model}"
	echo "dtb_md5=${dtb_md5} mode=${mode}"
	echo "dri=${dri}"
	echo "mmc0=${mmc0}"
	echo "battery=${battery} gpu_freq=${gpu}"
	echo "wifi=${wifi}"
	echo "errors=${errors}"
} >> "${log}"

sync

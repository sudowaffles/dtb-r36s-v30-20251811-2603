#!/usr/bin/env bash
# Runs N suspend/resume cycles using the rk808 RTC alarm as the wake source.
set -uo pipefail

cycles="${1:-3}"
delay="${2:-5}"
log="/boot/suspend-matrix.log"
dtb_md5="$(md5sum /boot/rk3326-r36s-linux.dtb 2>/dev/null | awk '{print $1}')"

{
	echo "=== suspend matrix start $(date -Is) ==="
	echo "cycles=${cycles} delay_s=${delay} dtb_md5=${dtb_md5}"
} > "${log}"

# Give the caller time to return before the first suspend.
sleep 3

for i in $(seq 1 "${cycles}"); do
	echo "=== cycle ${i} start $(date -Is) ===" >> "${log}"
	echo 0 > /sys/class/rtc/rtc0/wakealarm 2>/dev/null || true
	rtcwake -m mem -s "${delay}" -d /dev/rtc0 >> "${log}" 2>&1
	rc=$?
	echo "=== cycle ${i} end $(date -Is) rc=${rc} ===" >> "${log}"
	dmesg | grep -E 'PM: suspend entry|Suspended for|PM: resume of devices|PM: suspend exit|Disabling non-boot CPUs|Enabling non-boot CPUs' | tail -10 >> "${log}"
	sleep 2
done

echo "=== suspend matrix done $(date -Is) ===" >> "${log}"
sync

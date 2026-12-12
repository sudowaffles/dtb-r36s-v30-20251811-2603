#!/usr/bin/env bash
# Test USB host mode on the shared WiFi/OTG port without changing the DTB.
# The dArkOSen WiFi scripts are used to switch the port; WiFi is restored at the end.
set -uo pipefail

log="/boot/otg-host-test.log"
mnt="/tmp/otg-host-mnt"
{
	echo "=== OTG host test start $(date -Is) ==="
	echo "dtb_md5=$(md5sum /boot/rk3326-r36s-linux.dtb 2>/dev/null | awk '{print $1}')"
} > "${log}"

cp -f /etc/modprobe.d/blacklist.conf /tmp/otg-blacklist.bak 2>/dev/null || true
cp -f /etc/wifi_disabled_modules.list /tmp/otg-modules.bak 2>/dev/null || true

echo "--- disable wifi / switch to OTG ---" >> "${log}"
/usr/local/bin/wifi_disable.sh >> "${log}" 2>&1 || echo "wifi_disable rc=$?" >> "${log}"

for i in $(seq 1 30); do
	[ -b /dev/sda1 ] && break
	sleep 1
done

{
	echo "--- block devices ---"
	lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT 2>/dev/null
	echo "--- usb ---"
	lsusb 2>/dev/null
} >> "${log}"

mkdir -p "${mnt}"
if [ -b /dev/sda1 ]; then
	if mount -o ro /dev/sda1 "${mnt}" >> "${log}" 2>&1 \
		|| mount -t vfat -o ro /dev/sda1 "${mnt}" >> "${log}" 2>&1 \
		|| mount -t exfat -o ro /dev/sda1 "${mnt}" >> "${log}" 2>&1 \
		|| ntfs-3g -o ro /dev/sda1 "${mnt}" >> "${log}" 2>&1; then
		echo "MOUNT_OK" >> "${log}"
		find "${mnt}" -maxdepth 2 -printf '%y %p\n' 2>/dev/null | head -50 >> "${log}"
		umount "${mnt}" >> "${log}" 2>&1 || true
	else
		echo "MOUNT_FAIL" >> "${log}"
	fi
else
	echo "NO_SDA1" >> "${log}"
fi

echo "--- restore wifi ---" >> "${log}"
/usr/local/bin/wifi_enable.sh >> "${log}" 2>&1 || echo "wifi_enable rc=$?" >> "${log}"

for i in $(seq 1 40); do
	if ip link show wlan0 2>/dev/null | grep -q "state UP"; then
		break
	fi
	sleep 1
done

if ! ip link show wlan0 2>/dev/null | grep -q "state UP"; then
	echo "wifi did not return; restoring blacklist fallback" >> "${log}"
	cp -f /tmp/otg-blacklist.bak /etc/modprobe.d/blacklist.conf 2>/dev/null || true
	rm -f /etc/wifi_disabled_modules.list 2>/dev/null || true
	for mod in 8188eu r8188eu rtl8723bu; do
		modprobe "${mod}" 2>/dev/null || true
	done
	rfkill unblock wifi 2>/dev/null || true
	nmcli radio wifi on 2>/dev/null || true
	systemctl restart wpa_supplicant 2>/dev/null || true
fi

{
	echo "--- post wifi ---"
	ip -br link show wlan0 2>/dev/null
	iw dev wlan0 link 2>/dev/null | head -5
	echo "=== OTG host test done $(date -Is) ==="
} >> "${log}"

sync

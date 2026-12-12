#!/usr/bin/env bash
# Expose a small FAT image over USB mass-storage gadget for a PC test.
# The shared WiFi/OTG port is switched off WiFi first; WiFi is restored at the end.
set -uo pipefail

log="/boot/otg-gadget-test.log"
img="/home/ark/otg-gadget.img"
mnt="/tmp/otg-gadget-mnt"
G="/sys/kernel/config/usb_gadget/r36"

{
	echo "=== OTG gadget test start $(date -Is) ==="
	echo "dtb_md5=$(md5sum /boot/rk3326-r36s-linux.dtb 2>/dev/null | awk '{print $1}')"
} > "${log}"

cp -f /etc/modprobe.d/blacklist.conf /tmp/otg-gadget-blacklist.bak 2>/dev/null || true
cp -f /etc/wifi_disabled_modules.list /tmp/otg-gadget-modules.bak 2>/dev/null || true

modprobe libcomposite >> "${log}" 2>&1 || true
modprobe usb_f_mass_storage >> "${log}" 2>&1 || true

echo "--- create partitioned FAT image ---" >> "${log}"
rm -f "${img}"
dd if=/dev/zero of="${img}" bs=1M count=16 >> "${log}" 2>&1
printf 'label: dos\nstart=2048, size=28672, type=c\n' | sfdisk "${img}" >> "${log}" 2>&1 || true
loop="$(losetup -Pf --show "${img}" 2>>"${log}")"
echo "loop=${loop}" >> "${log}"
mkdir -p "${mnt}"
if [ -n "${loop}" ] && [ -b "${loop}p1" ]; then
	mkfs.vfat "${loop}p1" >> "${log}" 2>&1 || true
	if mount "${loop}p1" "${mnt}" >> "${log}" 2>&1; then
		echo "R36S USB gadget test $(date -Is)" > "${mnt}/README.txt"
		sync
		umount "${mnt}" >> "${log}" 2>&1 || true
	fi
	losetup -d "${loop}" >> "${log}" 2>&1 || true
fi

echo "--- disable wifi / switch port ---" >> "${log}"
/usr/local/bin/wifi_disable.sh >> "${log}" 2>&1 || echo "wifi_disable rc=$?" >> "${log}"
sleep 2

echo "--- create gadget ---" >> "${log}"
rm -rf "${G}" 2>/dev/null || true
mkdir -p "${G}"
echo 0x1d6b > "${G}/idVendor"
echo 0x0104 > "${G}/idProduct"
echo 0x0100 > "${G}/bcdDevice"
echo 0x0200 > "${G}/bcdUSB"
mkdir -p "${G}/strings/0x409"
echo "R36S" > "${G}/strings/0x409/manufacturer"
echo "R36S USB gadget test" > "${G}/strings/0x409/product"
echo "0123456789" > "${G}/strings/0x409/serialnumber"
mkdir -p "${G}/configs/c.1/strings/0x409"
echo "mass storage" > "${G}/configs/c.1/strings/0x409/configuration"
mkdir -p "${G}/functions/mass_storage.0"
echo "${img}" > "${G}/functions/mass_storage.0/lun.0/file"
ln -s "${G}/functions/mass_storage.0" "${G}/configs/c.1/"

udc="$(ls /sys/class/udc 2>/dev/null | head -1)"
echo "udc=${udc}" >> "${log}"
if [ -n "${udc}" ]; then
	echo "${udc}" > "${G}/UDC" >> "${log}" 2>&1
	echo "bound $(cat /sys/class/udc/${udc}/state 2>/dev/null)" >> "${log}"
	for i in $(seq 1 120); do
		state="$(cat /sys/class/udc/${udc}/state 2>/dev/null)"
		[ "${state}" = "configured" ] && break
		sleep 1
	done
	echo "udc_state=$(cat /sys/class/udc/${udc}/state 2>/dev/null)" >> "${log}"
	lsusb >> "${log}" 2>&1
	echo "--- waiting 60s for PC inspection ---" >> "${log}"
	sleep 60
	echo "" > "${G}/UDC" >> "${log}" 2>&1 || true
fi

rm -f "${G}/configs/c.1/mass_storage.0" 2>/dev/null || true
rmdir "${G}/functions/mass_storage.0" "${G}/configs/c.1/strings/0x409" "${G}/configs/c.1" "${G}/strings/0x409" "${G}" 2>/dev/null || true

echo "--- restore wifi ---" >> "${log}"
/usr/local/bin/wifi_enable.sh >> "${log}" 2>&1 || echo "wifi_enable rc=$?" >> "${log}"
for i in $(seq 1 40); do
	ip link show wlan0 2>/dev/null | grep -q "state UP" && break
	sleep 1
done
if ! ip link show wlan0 2>/dev/null | grep -q "state UP"; then
	echo "wifi did not return; restore fallback" >> "${log}"
	cp -f /tmp/otg-gadget-blacklist.bak /etc/modprobe.d/blacklist.conf 2>/dev/null || true
	rm -f /etc/wifi_disabled_modules.list 2>/dev/null || true
	for mod in 8188eu r8188eu rtl8723bu; do modprobe "${mod}" 2>/dev/null || true; done
	rfkill unblock wifi 2>/dev/null || true
	nmcli radio wifi on 2>/dev/null || true
	systemctl restart wpa_supplicant 2>/dev/null || true
fi

{
	echo "--- post wifi ---"
	ip -br link show wlan0 2>/dev/null
	iw dev wlan0 link 2>/dev/null | head -5
	echo "=== OTG gadget test done $(date -Is) ==="
} >> "${log}"

sync

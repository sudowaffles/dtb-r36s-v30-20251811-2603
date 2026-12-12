#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
	exec sudo -n "$0" "$@"
fi

systemctl disable --now cold-boot-log.service 2>/dev/null || true
rm -f /etc/systemd/system/cold-boot-log.service /usr/local/bin/cold-boot-log.sh
systemctl daemon-reload

echo "cold-boot logger removed"
echo "log retained at /boot/cold-boot-matrix.log"

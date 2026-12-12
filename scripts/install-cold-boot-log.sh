#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"

if [ "$(id -u)" -ne 0 ]; then
	exec sudo -n "$0" "$@"
fi

install -m 755 "${root}/scripts/cold-boot-log.sh" /usr/local/bin/cold-boot-log.sh
install -m 644 "${root}/scripts/cold-boot-log.service" /etc/systemd/system/cold-boot-log.service
systemctl daemon-reload
systemctl enable cold-boot-log.service

echo "cold-boot logger installed"
echo "log: /boot/cold-boot-matrix.log"
echo "run 'scripts/cold-boot-report.sh' after the power-cycle matrix"

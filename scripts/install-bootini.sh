#!/usr/bin/env bash
# Install the reference boot.ini with a timestamped backup.
#
# Only run this when you know the root= line matches your image. The shipped
# file is validated for the dArkOSen image on /dev/mmcblk0p2.
#
# usage: install-bootini.sh [source-boot.ini]
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib-install.sh
. "${here}/lib-install.sh"

src="${1:-boot/boot.ini}"
target="/boot/boot.ini"

SCRIPT_PATH="${here}/$(basename "$0")"
ORIG_ARGS=("$@")

install_file "${src}" "${target}" \
	"verify the load line matches the installed DTB; a wrong name can stop boot" no

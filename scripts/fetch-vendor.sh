#!/usr/bin/env bash
set -euo pipefail

repo="djparentx/rg351-kernel-dArkOSen"
ref="7b7a28c558187315a0f73a96dd415f59a2d899a4"
base="https://raw.githubusercontent.com/${repo}/${ref}"
root="$(cd "$(dirname "$0")/.." && pwd)"
vendor="${root}/src/vendor"

mkdir -p "${vendor}/include/dt-bindings/input"

fetch() {
	local src="$1" dst="$2"
	mkdir -p "$(dirname "${dst}")"
	curl -fsSL "${base}/${src}" -o "${dst}"
}

fetch "arch/arm64/boot/dts/rockchip/px30.dtsi" "${vendor}/px30.dtsi"
fetch "arch/arm64/boot/dts/rockchip/rk3326.dtsi" "${vendor}/rk3326.dtsi"
fetch "arch/arm64/boot/dts/rockchip/rk3326-linux.dtsi" "${vendor}/rk3326-linux.dtsi"
fetch "arch/arm64/boot/dts/rockchip/px30-dram-default-timing.dtsi" "${vendor}/px30-dram-default-timing.dtsi"

for h in \
	clock/px30-cru.h \
	clock/rockchip-ddr.h \
	display/drm_mipi_dsi.h \
	display/media-bus-format.h \
	gpio/gpio.h \
	input/input.h \
	interrupt-controller/arm-gic.h \
	interrupt-controller/irq.h \
	memory/px30-dram.h \
	pinctrl/rockchip.h \
	power/px30-power.h \
	sensor-dev.h \
	soc/rockchip,boot-mode.h \
	soc/rockchip-system-status.h \
	suspend/rockchip-px30.h \
	thermal/thermal.h
do
	fetch "include/dt-bindings/${h}" "${vendor}/include/dt-bindings/${h}"
done

fetch "include/uapi/linux/input-event-codes.h" "${vendor}/include/linux-event-codes.h"
printf '#include <linux-event-codes.h>\n' > "${vendor}/include/dt-bindings/input/linux-event-codes.h"

echo "fetched vendor DTSI at ${ref}"

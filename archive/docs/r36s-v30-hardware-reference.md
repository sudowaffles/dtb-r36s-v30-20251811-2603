# Referensi Hardware — R36S V30 (RK3326)

**Perangkat:** Game Console R36S V30, PCB lot 2603, 2025-11-18
**SoC:** Rockchip RK3326 (4× Cortex-A35, Mali-G31 MP2)
**PMIC:** RK817 (`0x20` di I2C0, chip id `0x8170`)
**Kernel:** Linux 4.4.189 aarch64 (vendor Rockchip)
**DTB aktif:** `Game Console R36S V30 (2025-11-18, PCB lot 2603)`
**Sumber:** `regulator_summary`, `/proc/device-tree`, `debugfs/pinctrl`, `debugfs/gpio`, `dmesg` — semua read-only.

Dokumen pendamping: `rk3326-r36s-v30-audit.md` (audit lengkap + deep dive).

---

## 1. Power Rails

### 1.1 Topologi

```
Baterai 1S Li-ion (3.0–4.2 V)
  │
  └── VSYS / vcc3v8_sys (regulator-fixed 3.8 V, selalu aktif)
        │
        ├── RK817 VCC1..VCC8  (input DCDC1-4 + LDO1-8)
        │     ├── DCDC1  vdd_logic   950–1150 mV  → GPU, DMC, VPU, logika
        │     ├── DCDC2  vdd_arm     950–1350 mV  → cluster CPU
        │     ├── DCDC3  vcc_ddr     (feedback mode) → DDR3L ~1.35 V
        │     ├── DCDC4  vcc_3v3     3300 mV      → io-domain vccio3-6
        │     ├── LDO1   vcc_1v0     1000 mV
        │     ├── LDO2   vcc1v8_soc  1800 mV      → SARADC, analog
        │     ├── LDO3   vcc1v0_soc  1000 mV
        │     ├── LDO4   vcc3v3_pmu  3300 mV      → PMU io-domain
        │     ├── LDO5   vccio_sd    1800 mV      → SD IO (vqmmc) + vccio1-2
        │     ├── LDO6   vcc_sd      1800–3000 mV → VDD kartu SD (vmmc)
        │     ├── LDO7   vcc_backlight 3300 mV    → backlight panel
        │     └── LDO8   vcc_lcd     2800 mV      → VDD panel
        │
        └── RK817 VCC9 ← BOOST (5.0–5.4 V)
              └── BOOST → OTG_SWITCH → VBUS OTG/USB
```

> Catatan: `vcc3v8_sys` tidak punya `vin-supply` di DT; ia merepresentasikan rail VSYS dari baterai/charger.

### 1.2 Tabel rail lengkap

| Rail | Blok | Rentang DT | Terukur | always-on / boot-on | Suspend | Konsumen utama | Catatan |
|---|---|---|---|---|---|---|---|
| `vcc3v8_sys` | fixed | 3.800.000 µV | 3800 mV | ya / — | — | VCC1-8 RK817 | rail sistem dari baterai |
| `vdd_logic` | DCDC1 | 950–1150 mV | **1050 mV** | ya / ya | on, 950 mV | `dmc`, `ff400000.gpu` | juga supply VPU/logika |
| `vdd_arm` | DCDC2 | 950–1350 mV | **1350 mV** | ya / ya | off | `cpu0` | tanpa DVS; efektif 1350 pada OPP tinggi |
| `vcc_ddr` | DCDC3 | — (tanpa min/max) | **500 mV** (artefak) | ya / ya | on | DDR3L | feedback mode; **jangan** percaya readback |
| `vcc_3v3` | DCDC4 | 3300 mV | 3300 mV | ya / ya | off | io-domain `vccio3-6` | dipakai 4 io-domain |
| `vcc_1v0` | LDO1 | 1000 mV | 1000 mV | **tidak** / — | off | — | tetap ON dari bootloader; tanpa konsumen |
| `vcc1v8_soc` | LDO2 | 1800 mV | 1800 mV | ya / ya | on | `ff288000.saradc` | analog 1.8 V |
| `vcc1v0_soc` | LDO3 | 1000 mV | 1000 mV | ya / ya | on | — | core SOC 1.0 V |
| `vcc3v3_pmu` | LDO4 | 3300 mV | 3300 mV | ya / ya | on | `ff010000.syscon:io-domains` (2×) | PMU IO |
| `vccio_sd` | LDO5 | **1800 mV fixed** | 1800 mV | ya / ya | on, 1800 mV | `dwmmc@ff370000`, `dwmmc@ff380000` (vqmmc), io-domain `vccio1-2` | `uboot_mode` dihapus |
| `vcc_sd` | LDO6 | 1800–3000 mV | **3000 mV** | — / ya | on, 3000 mV | kedua `dwmmc` (vmmc) | stok V30: 3.3 V |
| `vcc_backlight` | LDO7 | 3300 mV | 3300 mV | tidak / — | off | panel `backlight-supply` (`ff450000.dsi.0`) | PWM backlight |
| `vcc_lcd` | LDO8 | 2800 mV | 2800 mV | tidak / — | off | panel `power-supply` (`ff450000.dsi.0`) | VDD panel |
| `vcc_wifi` | LDO9 | 3300 mV | 3300 mV | ya / ya | off | — (tidak ada consumer terdaftar) | kemungkinan power WiFi USB |
| `boost` | BOOST | 5000–5400 mV | 5000 mV | ya / ya | — | `otg_switch`, VCC9 | 5 V untuk OTG |
| `otg_switch` | switch | — | 5000 mV | — / ya | — | VBUS OTG | dari boost |

### 1.3 Peta konsumen (dari `regulator_summary`)

| Rail | Konsumen yang terdaftar |
|---|---|
| `vdd_logic` | `dmc`, `ff400000.gpu`, deviceless |
| `vdd_arm` | `cpu0` |
| `vcc_3v3` | `ff140000.syscon:io-domains` ×4 (vccio3–6) |
| `vcc1v8_soc` | `ff288000.saradc` |
| `vcc3v3_pmu` | `ff010000.syscon:io-domains` ×2 (pmuio1–2) |
| `vccio_sd` | `ff380000.dwmmc`, `ff370000.dwmmc`, `ff140000.syscon:io-domains` ×2 (vccio1–2) |
| `vcc_sd` | `ff380000.dwmmc`, `ff370000.dwmmc` |
| `vcc_backlight` | `ff450000.dsi.0` |
| `vcc_lcd` | `ff450000.dsi.0` |
| `boost` | deviceless; menyuplai `otg_switch` |
| `vcc_ddr` | deviceless (DDR controller tidak memakai regulator API) |

### 1.4 Catatan penting

1. **`vcc_ddr` 500 mV bukan kerusakan.** dmesg: `support dcdc3 fb mode:-22`. DCDC3 berjalan dengan pembagi feedback eksternal; register/sysfs tidak merepresentasikan tegangan DDR sebenarnya. Jangan set `regulator-min/max` berdasarkan angka ini.
2. **`vdd_arm` tanpa DVS.** Tidak ada `dvs0/dvs1 gpio`; rail fixed 1350 mV pada OPP tinggi. Patch `darkosen-oc` membatasi policy CPU ke 1296 MHz.
3. **`vcc_sd` 3.0 V, bukan 3.3 V.** Stok V30 memakai 3.3 V; kartu SD saat ini tetap jalan (SDR104), tetapi kompatibilitas kartu lain bisa lebih baik di 3.3 V.
4. **`vccio_sd` fixed 1.8 V.** Stok V30 punya `uboot_mode` + `regulator-uboot-*` (1.8–3.3 V) agar U-Boot bisa init kartu di 3.3 V; DTB aktif menghapusnya. Risiko pada kartu yang butuh init 3.3 V.
5. **`vcc_1v0` tidak `always-on`** tetapi terbaca 1000 mV — kemungkinan dinyalakan bootloader. Jika dimatikan, ±1.0 V core bisa hilang; verifikasi bila mengubah DT.
6. **`vcc_wifi` tanpa konsumen.** LDO9 selalu aktif; pastikan memang memberi daya modul WiFi USB (atau tidak dipakai).

---

## 2. GPIO Map

### 2.1 Penomoran

- Basis bank: `gpio0 = 0`, `gpio1 = 32`, `gpio2 = 64`, `gpio3 = 96`.
- Nomor global = basis bank + nomor pin dalam bank (RK_PA0..D7 = 0..31).
- `gpio509–511` adalah GPIO milik RK817 (PMIC), bukan SoC.

### 2.2 Pin yang diklaim / punya fungsi

| GPIO | Bank/Pin | Fungsi | Owner / konsumen | Pull | Drive | Level | Catatan |
|---|---|---|---|---|---|---|---|
| 3 | gpio0 RK_PA3 | SD card detect (`sdmmc-det`) | `cd` | pull-up | 8 mA | 0 | kartu terpasang = low |
| 4 | gpio0 RK_PA4 | PMIC sleep/reset (`soc_slppin_rst`) | PMIC pinctrl | disabled | 2 mA | — | **jangan dipakai lain**; state berubah saat sleep/poweroff |
| 8 | gpio0 RK_PB0 | I2C0 SCL | `ff180000.i2c` | disabled | 2 mA | — | PMIC bus |
| 9 | gpio0 RK_PB1 | I2C0 SDA | `ff180000.i2c` | disabled | 2 mA | — | PMIC bus |
| 10 | gpio0 RK_PB2 | PMIC IRQ (level low) | IRQ `rk817` | pull-up | 2 mA | 1 | IRQ 52; muncul “unclaimed” di pinmux dump |
| 11 | gpio0 RK_PB3 | DC detect | `rk817_dc_det` | disabled | 2 mA | 0 | IRQ 53, 17 event |
| 15 | gpio0 RK_PB7 | PWM0 | `ff200000.pwm` | disabled | 2 mA | — | getaran/rumble |
| 16 | gpio0 RK_PC0 | PWM1 | `ff200010.pwm` | disabled | 2 mA | — | **backlight** |
| 17 | gpio0 RK_PC1 | GPIO | `?` (heartbeat DTB) | pull-down | 2 mA | 0 | LED fisik **bukan** di sini; lihat 2.5 |
| 18 | gpio0 RK_PC2 | I2C1 SCL | `ff190000.i2c` | disabled | 2 mA | — | |
| 19 | gpio0 RK_PC3 | I2C1 SDA | `ff190000.i2c` | disabled | 2 mA | — | |
| 34 | gpio1 RK_PA2 | Tombol A | `BTN-A` | pull-up | 8 mA | 1 | |
| 37 | gpio1 RK_PA5 | Tombol B | `BTN-B` | pull-up | 8 mA | 1 | |
| 38 | gpio1 RK_PA6 | Tombol Y | `BTN-Y` | pull-up | 8 mA | 1 | |
| 39 | gpio1 RK_PA7 | Tombol X | `BTN-X` | pull-up | 8 mA | 1 | |
| 44 | gpio1 RK_PB4 | D-Pad Up | `DPAD-UP` | pull-up | 8 mA | 1 | |
| 45 | gpio1 RK_PB5 | D-Pad Down | `DPAD-DOWN` | pull-up | 8 mA | 1 | |
| 46 | gpio1 RK_PB6 | D-Pad Left | `DPAD-LEFT` | pull-up | 8 mA | 1 | |
| 47 | gpio1 RK_PB7 | D-Pad Right | `DPAD-RIGHT` | pull-up | 8 mA | 1 | |
| 48 | gpio1 RK_PC0 | UART1 TX | `ff158000.serial` | pull-up | 4 mA | — | tidak dipakai konsol |
| 49 | gpio1 RK_PC1 | UART1 RX | `ff158000.serial` | pull-up | 4 mA | — | |
| 50 | gpio1 RK_PC2 | UART1 CTS | `ff158000.serial` | disabled | 4 mA | — | |
| 52–57 | gpio1 RK_PC4–PD1 | SDIO CMD/CLK/D0–D3 | `ff380000.dwmmc` | pull-up/none | 8 mA | — | slot SDIO tanpa kartu |
| 58–63 | gpio1 RK_PD2–PD7 | SDMMC D0–D3/CLK/CMD | `ff370000.dwmmc` | pull-up/none | 8 mA | — | **SD root** |
| 64 | gpio2 RK_PA0 | Volume Up | `VOLUMEUP` | pull-up | 4 mA | 1 | |
| 65 | gpio2 RK_PA1 | Volume Down | `VOLUMEDOWN` | pull-up | 4 mA | 1 | |
| 66 | gpio2 RK_PA2 | Thumb L | `BTN-THUMBL` | pull-up | 4 mA | 1 | |
| 67 | gpio2 RK_PA3 | Thumb R | `BTN-THUMBR` | pull-up | 4 mA | 1 | |
| 68 | gpio2 RK_PA4 | Function | `BTN-FUNCTION` | pull-up | 4 mA | 1 | |
| 69 | gpio2 RK_PA5 | (mux `btn-pins`) | — | pull-up | 4 mA | 1 | mux-only, tanpa konsumen |
| 70 | gpio2 RK_PA6 | L1 | `BTN-L1` | pull-up | 4 mA | 1 | |
| 71 | gpio2 RK_PA7 | R1 | `BTN-R1` | pull-up | 4 mA | 1 | |
| 76 | gpio2 RK_PB4 | UART2 TX (konsol) | `fiq-debugger` | pull-up | 2 mA | — | console `ttyFIQ0` |
| 77 | gpio2 RK_PB5 | **LED fisik** | `sysfs` | pull-down | 2 mA | 1 | 1=merah, 0=hijau (userspace) |
| 78 | gpio2 RK_PB6 | UART2 RX (konsol) | `fiq-debugger` | pull-up | 2 mA | — | |
| 81 | gpio2 RK_PC1 | I2S1 LRCK | `ff070000.i2s` | disabled | 4 mA | — | audio |
| 82 | gpio2 RK_PC2 | I2S1 SCLK | `ff070000.i2s` | disabled | 4 mA | — | |
| 83 | gpio2 RK_PC3 | I2S1 MCLK | `rk817-codec` | disabled | 4 mA | — | |
| 84 | gpio2 RK_PC4 | I2S1 SDO | `ff070000.i2s` | disabled | 4 mA | — | |
| 85 | gpio2 RK_PC5 | I2S1 SDI | `ff070000.i2s` | disabled | 4 mA | — | |
| 86 | gpio2 RK_PC6 | Headphone detect | `Headphone detection` | pull-down | 4 mA | 1 | active-low |
| 104 | gpio3 RK_PB0 | Amux select B | `amux-sel-b` | pull-down | 4 mA | 1 | joystick mux |
| 105 | gpio3 RK_PB1 | Select | `BTN-SELECT` | pull-up | 4 mA | 1 | |
| 106 | gpio3 RK_PB2 | L2 | `BTN-L2` | pull-up | 4 mA | 1 | |
| 107 | gpio3 RK_PB3 | Amux select A | `amux-sel-a` | pull-down | 4 mA | 1 | |
| 108 | gpio3 RK_PB4 | Start | `BTN-START` | pull-up | 4 mA | 1 | |
| 109 | gpio3 RK_PB5 | Amux enable | `amux-en` | pull-down | 4 mA | 0 | |
| 110 | gpio3 RK_PB6 | SDIO card detect | `cd` | pull-down | 4 mA | 1 | debounce tidak didukung |
| 111 | gpio3 RK_PB7 | R2 | `BTN-R2` | pull-up | 4 mA | 1 | |
| 112 | gpio3 RK_PC0 | DSI panel reset | `reset-gpios` | pull-down | 4 mA | 1 | active-low |
| 116 | gpio3 RK_PC4 | **kandidat speaker enable** | — | pull-down | 4 mA | 0 | dipakai Y3506 sebagai `spk-ctl` |
| 509–511 | RK817 GPIO0–2 | PMIC GPIO | `rk817-gpio` | — | — | — | 3 pin PMIC |

### 2.3 Pin tanpa klaim (69 pin)

```
0,1,2,5,6,7,10*,12,13,14,20–31,
32,33,35,36,40–43,51,
72–75,79,80,87–95,
96–103,113–115,116*,117–127
```

\* `10` = PMIC IRQ (fungsional, tidak muncul sebagai owner GPIO); `116` = kandidat speaker enable.

### 2.4 Grup pinctrl

| Grup | Pin | Konsumen |
|---|---|---|
| `pmic_int` | gpio0-10, gpio0-11 | RK817 (IRQ + DC detect) |
| `soc_slppin_slp/gpio/rst` | gpio0-4 | PMIC sleep/poweroff/reset |
| `i2c0-xfer` | gpio0-8/9 | PMIC I2C |
| `i2c1-xfer` | gpio0-18/19 | I2C1 |
| `pwm0-pin` | gpio0-15 | rumble |
| `pwm1-pin` | gpio0-16 | backlight |
| `btn-pins` | 22 pin (bank1/2/3) | `odroidgo3-joypad` + `gpio-keys` |
| `sdmmc-*` | gpio1-58..63 | SD root |
| `sdio-*` | gpio1-52..57 | SDIO |
| `uart1-*` | gpio1-48/49/50 | UART1 |
| `uart2m1-xfer` | gpio2-76/78 | konsol |
| `i2s1-2ch-*` | gpio2-81..85 | audio |
| `led-pins` | gpio0-17 | heartbeat DTB (salah pin) |

### 2.5 Pin khusus / jebakan

1. **GPIO77 = LED fisik.** Bukti: `Change LED to Red/Green.sh`, `batt_life_warning.py`, `fix_power_led` semuanya memakai `gpio77`. Dua service mengekspor 77 → `EBUSY -16` benign.
2. **GPIO17 = heartbeat DTB aktif**, bukan LED. Stok V30 tidak memakainya; varian lain memakainya sebagai `bat_low_gpio`. Hapus heartbeat kecuali skematik membuktikan ada LED.
3. **GPIO116 = kandidat speaker enable.** Hanya Y3506 yang mendeklarasikan `spk-ctl-gpios = <&gpio3 RK_PC4 ...>`. Di board ini pin unclaimed, output 0. Uji sebelum menambahkan.
4. **GPIO110 = CD SDIO** dengan pull-down dan debounce tidak didukung (`missing set_debounce`). Andalkan `card-detect-delay` 800 ms.
5. **GPIO69** dimasukkan ke `btn-pins` tetapi tidak diminta driver; hanya mux/pull-up. Tidak berbahaya.
6. **GPIO112** reset panel active-low; level 1 = tidak reset.
7. **GPIO10** adalah IRQ PMIC; jangan dipakai sebagai GPIO biasa.

### 2.6 Verifikasi cepat

```bash
cat /sys/kernel/debug/gpio
cat /sys/kernel/debug/pinctrl/*/pinmux-pins
cat /sys/kernel/debug/pinctrl/*/pinconf-pins
cat /sys/kernel/debug/pinctrl/*/pinctrl-handles
grep -E 'gpio0|rk817' /proc/interrupts
```

---

## 3. Panel

### 3.1 Identitas

| Item | Nilai |
|---|---|
| Ukuran | 3.5" (52 × 70 mm, diagonal ±87 mm) |
| Resolusi | 640 × 480 |
| Controller | **NV3051D/NV3052** (pola init `FF 30/52/01`, BK2, BK3) |
| Interface | MIPI DSI, **4 lane**, RGB888 |
| Compatible DT aktif | `elida,kd35t133`, `simple-panel-dsi` (**salah**: kd35t133 = 320×480) |
| Driver yang match | `simple-panel-dsi` (satu-satunya di `Image`) |
| Init sequence | 763 byte, **153 perintah DCS**, hash `b574da72` |

### 3.2 Konfigurasi DSI

```dts
dsi@ff450000 {
    compatible = "rockchip,px30-mipi-dsi";
    phys = <&mipi_dphy>;
    phy-names = "mipi_dphy";
    rockchip,grf = <&grf>;
    status = "okay";
    panel@0 {
        compatible = "elida,kd35t133", "simple-panel-dsi";
        reg = <0>;
        backlight = <&backlight>;
        backlight-supply = <&vcc_backlight>;   /* 3.3 V */
        power-supply    = <&vcc_lcd>;         /* 2.8 V */
        reset-gpios = <&gpio3 RK_PC0 GPIO_ACTIVE_LOW>;  /* GPIO112 */
        dsi,flags  = <0x0a03>;   /* video + burst + EOT + HSE */
        dsi,format = <MIPI_DSI_FMT_RGB888>;
        dsi,lanes  = <4>;
        width-mm = <52>; height-mm = <70>;
        prepare-delay-ms = <20>;
        reset-delay-ms   = <1>;
        init-delay-ms    = <20>;
        enable-delay-ms   = <120>;
        disable-delay-ms  = <50>;
        unprepare-delay-ms = <20>;
    };
};
```

### 3.3 Timing: aktif vs stok V30 vs mainline

| Parameter | Aktif (overclock) | Stok V30 | Mainline R36S |
|---|---|---|---|
| `clock-frequency` | **58.000.000** | 29.000.000 | 29.000.000 |
| hactive × vactive | 640 × 480 | 640 × 480 | 640 × 480 |
| hfront / hsync / hback | **300 / 200 / 300** | 46 / 2 / 44 | 46 / 2 / 44 |
| vfront / vsync / vback | **17 / 5 / 13** | 165 / 2 / 14 | 165 / 2 / 14 |
| Total H × V | 1440 × 515 | 732 × 661 | 732 × 661 |
| Refresh | **≈78,21 Hz** | ≈59,94 Hz | ≈59,94 Hz |
| Bitrate DSI (4 lane, 24 bpp) | **348 Mbps/lane** | 174 Mbps/lane | 174 Mbps/lane |
| Mode DRM | `640x480p78` | `640x480p60` | `640x480p60` |

Bukti runtime:

```
# /sys/kernel/debug/dri/0/summary
Display mode: 640x480p78
clk[58000] real_clk[58000] type[8] flag[8000000a]
H: 640 940 1140 1440
V: 480 497 502 515

# clk_summary
dclk_vopb = 58.000.000
```

### 3.4 Init sequence — ringkasan

Format Rockchip: `[type delay len data…]`.

| Fase | Contoh entry | Arti |
|---|---|---|
| Bank 0 | `15 00 02 ff 30`, `… ff 52`, `… ff 01` | pilih BK0 NV3051D |
| Power | `15 00 02 e3 00`, `25 10`, `28 6f`, `29 01`, `2a df` | setting power/panel |
| Gamma/format | `15 00 02 c3 0f`, `37 9c`, `38 a7`, `39 41`, … | |
| Bank 2 | `15 00 02 ff 30`, `… ff 52`, `… ff 02` | BK2 |
| Bank 3 | `15 00 02 ff 30`, `… ff 52`, `… ff 03` | BK3 |
| Akhir | `15 00 02 36 02` | address set |
| Akhir | `05 c8 01 11` | sleep out, delay **200 ms** |
| Akhir | `05 14 01 29` | display on, delay **20 ms** |

Sequence ini identik dengan **NV3051D “ArkOS Panel 4”** yang dipakai DTS mainline `icefirex/nixos-r36s` (29 MHz, 640×480).

### 3.5 Power, backlight, reset

| Sinyal | Sumber | Nilai | Catatan |
|---|---|---|---|
| VDD panel | `vcc_lcd` (LDO8) | 2.8 V | off saat suspend |
| Backlight power | `vcc_backlight` (LDO7) | 3.3 V | off saat suspend |
| Backlight PWM | `pwm1` (`ff200010`) | period 62.745 ns ≈ **15,94 kHz** | max brightness 160, default 51 |
| Reset | GPIO112 (gpio3 RK_PC0) | active-low | level 1 = tidak reset |
| Enable | tidak ada | — | mainline juga tidak memakai |

### 3.6 Masalah panel

1. **Overclock 78 Hz.** Semua varian 640×480 yang sehat memakai 29 MHz / 59,94 Hz. 58 MHz hanya berasal dari `rg351mp-kernel`. Risiko tearing/flicker/panel gagal cold boot.
2. **Compatible salah.** `elida,kd35t133` adalah driver 320×480; panel ini NV3051D 640×480. Di kernel vendor tidak match, tetapi menyesatkan untuk mainline/U-Boot.
3. **Tidak ada `enable-gpios`.** Mainline juga tidak memakai; jangan tambahkan tanpa skematik.
4. **`dsi,flags = 0x0a03`** = video + burst + EOT + HSE. Jika ada flicker, coba non-burst.
5. **Ukuran 52×70 mm** cocok dengan panel 3.5" 640×480; bukan panel 320×480.

### 3.7 Fragmen DTB yang disarankan

```dts
&dsi {
    panel@0 {
        compatible = "simple-panel-dsi";   /* atau rocknix,generic-dsi */
        reg = <0>;
        backlight = <&backlight>;
        backlight-supply = <&vcc_backlight>;
        power-supply = <&vcc_lcd>;
        reset-gpios = <&gpio3 RK_PC0 GPIO_ACTIVE_LOW>;
        dsi,flags = <0x0a03>;
        dsi,format = <MIPI_DSI_FMT_RGB888>;
        dsi,lanes = <4>;
        width-mm = <52>; height-mm = <70>;

        display-timings {
            native-mode = <&timing0>;
            timing0: timing0 {
                clock-frequency = <29000000>;
                hactive = <640>; vactive = <480>;
                hfront-porch = <46>;  hsync-len = <2>;  hback-porch = <44>;
                vfront-porch = <165>; vsync-len = <2>;  vback-porch = <14>;
                hsync-active = <0>; vsync-active = <0>;
                de-active = <0>; pixelclk-active = <1>;
            };
        };
    };
};
```

---

## 4. Ringkasan angka kunci

| Area | Nilai |
|---|---|
| CPU | 408–1512 MHz di OPP, **policy max 1296 MHz** (patch OC) |
| GPU | 400/480/520 MHz, `simple_ondemand` |
| DMC | 528/666/786 MHz, `dmc_ondemand`, transisi aktif |
| RAM | ~1 GB DDR3L |
| Panel | 640×480, 4 lane, **58 MHz / 78,2 Hz** (aktif) |
| SD | 150 MHz, SDR104, 1.8 V, 4-bit |
| Baterai | 1S Li-ion, 3.38 Ah, cutoff DT 3.0 V |
| LED | GPIO77 (1=merah, 0=hijau) |
| HP detect | GPIO86 active-low |
| Speaker amp | kandidat GPIO116 (belum terbukti) |
| DSI reset | GPIO112 active-low |
| Backlight | PWM1, 15,94 kHz |

---

*Referensi ini disusun read-only. Semua perubahan DTB sebaiknya diuji di SD cadangan.*

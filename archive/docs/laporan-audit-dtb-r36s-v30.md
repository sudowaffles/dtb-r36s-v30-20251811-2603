# Laporan Audit Hardware & DTB — R36S V30 (RK3326)

**Tanggal audit:** 12 Desember 2026
**Perangkat:** Game Console R36S V30, PCB lot 2603, tanggal board 2025-11-18
**SoC:** Rockchip RK3326 (4× Cortex-A35, Mali-G31 MP2)
**PMIC:** RK817 (`0x20` di I2C0, chip id `0x8170`)
**Kernel:** Linux 4.4.189 aarch64 (vendor Rockchip + patch `darkosen-oc`)
**Distro:** Debian 13, root btrfs di SD 64 GB
**DTB aktif:** `Game Console R36S V30 (2025-11-18, PCB lot 2603)`
**Compatible aktif:** `rockchip,rk3326-r36s-linux`, `gameconsole,r36s-v30`, `rockchip,rk3326`

> Dokumen ini merangkum seluruh audit read-only: `dmesg`, `sysfs`, `debugfs`, dekompilasi FDT, uji audio, uji GPIO, SARADC, serta siklus suspend/resume. Tujuannya menjadi **dasar penyusunan DTB V30** dan daftar temuan yang harus diverifikasi sebelum flashing.

---

## 1. Ringkasan Eksekutif

Perangkat **boot dan berjalan**, tetapi DTB aktif adalah **hibrida** yang tidak identik dengan DTB stok V30. Beberapa regresi nyata sudah terbukti, terutama **amplifier speaker tidak pernah di-enable** dan **deteksi jack headphone tidak berfungsi**.

| Prioritas | Temuan | Dampak | Status |
|---|---|---|---|
| **P0** | GPIO116 = enable amplifier speaker (active-high), tetapi tidak ada `spk-ctl-gpios`/`use-ext-amplifier` di DTB | Speaker hanya aktif jika GPIO116=1; DTB tidak mengontrolnya | **Terverifikasi via uji dengar** |
| **P0** | Panel dijalankan 58 MHz / **78,2 Hz**, stok V30 29 MHz / 60 Hz | Overclock panel, risiko tearing/instability | Terverifikasi |
| **P0** | `simple-audio-card,routing` memakai widget yang tidak ada | Semua route ASoC gagal; capture/mic tidak jalan | Terverifikasi dari dmesg |
| **P0** | Compatible panel `elida,kd35t133` (320×480) untuk panel NV3051D 640×480 | Salah driver jika diporting ke mainline/U-Boot | Terverifikasi |
| **P1** | Deteksi jack headphone (GPIO86) tidak pernah berubah | Auto-switch/mute speaker tidak bekerja | Terverifikasi via uji colok |
| **P1** | `vcc_sd` 3.0 V dan `vccio_sd` fixed 1.8 V; `uboot_mode` dihapus | Kompatibilitas kartu SD bisa bermasalah | Terverifikasi |
| **P1** | Baterai: cutoff 3000 mV, OCV mulai 3165 mV (stok 3300/3300) | Risiko mati mendadak di “0%” | Terverifikasi |
| **P1** | DMC probe sebelum DFI siap | `devfreq-event` hilang; warning saat resume | Terverifikasi |
| **P2** | Deadzone joypad 64 (stok 384) | Stick bisa drift | Terverifikasi |
| **P2** | LED: GPIO77 bicolor dipaksa merah oleh userspace | Warna biru/hijau tidak muncul | Terverifikasi |
| **P2** | CPU policy max 1296 MHz oleh patch `darkosen-oc` | OPP 1512 tidak pernah dipakai | Terverifikasi |

**Bukan kerusakan / jangan dikejar:** `vcc_ddr` 500 mV (artefak DCDC3 feedback mode), warning `PVTM failed to get rst` (normal di SoC ini), `rk817_fg` (driver tidak ada di kernel), unit `usb` power_supply 1000× (bug driver).

---

## 2. Identitas Perangkat & DTB

### 2.1 Inventaris

| Komponen | Terdeteksi | Catatan |
|---|---|---|
| SoC | RK3326 | 4× A35, Mali-G31 MP2 |
| RAM | ±1 GB DDR3L | `MemTotal 916.908 kB` |
| Storage | SD 64 GB `mmcblk0` | p1 vfat `/boot`, p2 btrfs `/`, p3 exfat `/roms` |
| eMMC | tidak ada | `dwmmc@ff390000` disabled |
| SPI NOR | tidak ada | `rksfc` ada, `/proc/mtd` kosong |
| WiFi | USB `0bda:0179` RTL8188ETV | `rtl8188eu` + `rtl8188fu` |
| Panel | 3.5" 640×480, 4 lane | controller NV3051D/NV3052 |
| PMIC | RK817 | charger + FG + codec + RTC |
| Audio | RK817 codec, I2S1 | speaker amp di GPIO116 |
| Tombol | joypad + gpio-keys | SARADC ch1 + amux 4 kanal |
| RTC | `rk808-rtc` | `/dev/rtc0` valid |

### 2.2 Tiga DTB yang dibandingkan

| | DTB aktif | Stok V30 | U-Boot |
|---|---|---|---|
| Path | `/boot/rk3326-r36s-linux.dtb` | `/boot/dtb/r36s/R36S-V30 2025-18-11 2603/rk3326-r36s-linux.dtb` | `/boot/rg351mp-uboot.dtb` |
| MD5 | `e7b42a79c0947161c9d206e601f78448` | `a5e03533b03de7206364f8339581b4b1` | `ea8d84c15ffb1c788b31fda245aa1393` |
| Model | Game Console R36S V30 (2025-11-18, PCB lot 2603) | R36S-V30 2025-11-18 2603 | R36S for linux based on Rockchip rk3326 |
| Compatible | + `gameconsole,r36s-v30` | hanya RK3326 | `rockchip,rk3326-rg351mp-linux` |
| Panel clock | 58 MHz / 78,2 Hz | 29 MHz / 59,94 Hz | 58 MHz / 78,2 Hz |
| Panel compatible | `elida,kd35t133`, `simple-panel-dsi` | `simple-panel-dsi` | `elida,kd35t133`, `simple-panel-dsi` |
| LED | heartbeat GPIO17 | bicolor GPIO77 | heartbeat GPIO17 + battery_low GPIO77 |
| `use-ext-amplifier` | tidak ada | ada | tidak ada |
| `spk-ctl-gpios` | tidak ada | tidak ada | tidak ada |
| `vccio_sd` | 1.8 V fixed | 1.8 V + `uboot_mode` 1.8–3.3 | 1.8–3.3 |
| `vcc_sd` | 1.8–3.0 V | 1.8–3.3 V + `uboot_mode` | 3.3 V fixed |
| Battery cutoff | 3000 mV | 3300 mV | — |

**Kesimpulan:** DTB aktif = relabel V30 + timing panel `rg351mp` (78 Hz) + LED/tombol gaya varian lain + regresi audio (amp ext hilang). U-Boot DTB identik dengan stok V30, tetapi tetap membawa timing 78 Hz (node timing dinamai `60Hz` meskipun angkanya 78 Hz).

---

## 3. Temuan per Subsystem

### 3.1 Panel / DSI

**Data aktif:**
- Mode DRM: `640x480p78`, `clk[58000] real_clk[58000]`.
- H: 640 / 940 / 1140 / 1440; V: 480 / 497 / 502 / 515.
- `dclk_vopb = 58 MHz`, `pclk_mipi_dsi = 100 MHz`.
- Init sequence: 763 byte, **153 perintah DCS**, hash `b574da72`.
- Pola `FF 30 / FF 52 / FF 01` + BK2/BK3 = **NV3051D/NV3052** (ArkOS Panel 4).
- `reset-gpios = GPIO112` active-low; `vcc_lcd 2.8 V`, `vcc_backlight 3.3 V`.
- Backlight PWM1, period `0xf519` = 62.745 ns ≈ 15,94 kHz.

**Perbandingan timing:**

| Parameter | Aktif | Stok V30 | Mainline R36S |
|---|---|---|---|
| clock | **58 MHz** | 29 MHz | 29 MHz |
| H front/sync/back | **300/200/300** | 46/2/44 | 46/2/44 |
| V front/sync/back | **17/5/13** | 165/2/14 | 165/2/14 |
| Refresh | **78,21 Hz** | 59,94 Hz | 59,94 Hz |
| Init sequence | sama | sama | sama |

**Temuan:**
1. Overclock 78 Hz. Stok V30 dan mainline memakai 60 Hz; 78 Hz hanya dari `rg351mp-kernel`.
2. Compatible `elida,kd35t133` salah (panel 320×480). Kernel vendor hanya punya `simple-panel-dsi`, jadi tidak crash, tetapi menyesatkan untuk mainline/U-Boot.
3. U-Boot juga memakai 78 Hz; stok V30 kernel berganti ke 60 Hz saat boot. DTB aktif mempertahankan 78 Hz agar tidak ada mode switch.
4. `dw-mipi-dsi` sempat mencatat `An underflow occurs in the Generic read FIFO` pada detik 1693 (sebelum suspend), bukan saat resume.

**Rekomendasi:** gunakan 29 MHz / 60 Hz untuk DTB V30 yang aman, atau 58 MHz hanya jika panel terbukti stabil. Perbaiki compatible menjadi `simple-panel-dsi` (atau `rocknix,generic-dsi` untuk mainline).

### 3.2 Power Rails & RK817

**Topologi:** Baterai 1S → `vcc3v8_sys` (fixed 3.8 V) → RK817 VCC1–8 → DCDC/LDO; VCC9 → BOOST 5 V → `otg_switch`.

| Rail | Blok | Nilai | Konsumen | Catatan |
|---|---|---|---|---|
| `vdd_logic` | DCDC1 | 950–1150 mV, aktif 1050 | `dmc`, `mali` | selalu ON |
| `vdd_arm` | DCDC2 | 950–1350 mV, 1350 | `cpu0` | tanpa DVS |
| `vcc_ddr` | DCDC3 | **500 mV (artefak)** | DDR3L | feedback mode |
| `vcc_3v3` | DCDC4 | 3300 mV | io-domain vccio3–6 | |
| `vccio_sd` | LDO5 | **1800 mV fixed** | vqmmc SD/SDIO + vccio1–2 | `uboot_mode` hilang |
| `vcc_sd` | LDO6 | 1800–3000 mV | vmmc SD/SDIO | stok 3.3 V |
| `vcc_lcd` | LDO8 | 2800 mV | panel | off saat suspend |
| `vcc_backlight` | LDO7 | 3300 mV | backlight | off saat suspend |
| `boost` | BOOST | 5000–5400 mV | `otg_switch` | 5 V OTG |
| `vcc_wifi` | LDO9 | 3300 mV | tidak ada consumer | perlu verifikasi |

**Temuan:**
1. `vcc_ddr` 500 mV adalah artefak DCDC3 feedback mode (`support dcdc3 fb mode:-22`), bukan rail DDR rusak.
2. Tidak ada DVS (`no dvs0/dvs1 gpio`); `vdd_arm` efektif 1350 mV.
3. `vcc_sd` 3.0 V dan `vccio_sd` fixed 1.8 V; stok V30 memakai 3.3 V + `uboot_mode` (1.8–3.3) agar U-Boot bisa init kartu di 3.3 V.
4. U-Boot DTB justru memakai `vccio_sd` 1.8–3.3 dan `vcc_sd` 3.3 V — inilah yang menyelamatkan inisialisasi SD saat kernel membatasi 1.8/3.0.
5. `rk817_fg` tidak ada di kernel; `charge_counter=0` bukan karena compatible.
6. Baterai aktif: cutoff 3000 mV, OCV 3165–4000 mV; stok V30: cutoff 3300, OCV 3300–4046.

**Rekomendasi:** kembalikan `vcc_sd` 3.3 V + `uboot_mode` LDO5/LDO6 seperti stok V30, set `power_off_thresd` 3300 mV dan OCV stok V30. Jangan mengubah `vcc_ddr` berdasarkan readback.

### 3.3 Audio — speaker amp & headphone

**Speaker (terverifikasi via uji dengar):**
- GPIO116 (`gpio3 RK_PC4`) di-export, `direction=out`, toggle 0/1.
- Hasil: **0 = speaker mati, 1 = speaker nyala**. GPIO116 = enable amplifier, **active-high**.
- DTB aktif tidak punya `spk-ctl-gpios`; driver RK817 mencari `spk-ctl` saat probe dan gagal (`lookup for GPIO spk-ctl failed`).
- **Fix:** tambahkan `spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>`, `use-ext-amplifier`, dan `spk-mute-delay-ms = <50>` di node codec.

**Routing ASoC:**
- dmesg: `no sink widget found for MIC_IN`, `no source widget found for HPOL/HPOR`, `Failed to add route ...`.
- Codec RK817 vendor tidak punya DAPM widget analog; hanya kcontrol kustom (`Playback Path`, `Capture MIC Path`, `Playback Volume`, `Record Volume`).
- **Fix:** hapus `simple-audio-card,routing` untuk kernel vendor ini. Jangan ganti ke `MIC`/`Headphones` — itu resep mainline, bukan driver vendor.
- `Capture MIC Path = MIC OFF`; set `Main Mic` jika mikrofon dipakai.
- `Playback Path = SPK_HP` (default) membuat speaker + headphone aktif bersamaan.

**Headphone detect:**
- `hp-det-gpio = GPIO86` active-low, `codec-hp-det = 1`.
- Earphone tercolok penuh, audio HP **berbunyi** saat `Playback Path=HP`.
- Tetapi GPIO86 tetap `in hi`, `Headphone Jack` tetap `off`, dan `evtest /dev/input/event1` tidak menghasilkan `SW_HEADPHONE_INSERT`.
- Scan seluruh GPIO saat colok/cabut tidak menemukan perubahan (hanya DPAD/amux).
- **Kesimpulan:** deteksi jack tidak terhubung ke GPIO86 / tidak berfungsi di unit ini. Bukan masalah polaritas (pin tidak berubah sama sekali).
- **Workaround:** pertahankan `Playback Path=SPK_HP`; HP tetap berbunyi. Auto-mute speaker tidak tersedia sampai pin detect ditemukan.

**Amplifier eksternal:** hanya varian Y3506 yang punya `spk-ctl-gpios` (GPIO116). Untuk V30, GPIO116 sudah terbukti; tambahkan ke DTB.

### 3.4 LED

- **GPIO77** (`gpio2 RK_PB5`) = LED bicolor. Stok V30: `led-high-color = "red"`, `led-low-color = "blue"` → **high = merah, low = biru**.
- Userspace ArkOS memakai GPIO77:
  - `fix_power_led` (dipanggil `fix-power-led.service` dan `351mp.service`) → `echo 1` (merah).
  - `batt_life_warning.py` versi `.red` → di atas 20% memaksa 1 (merah).
  - `Change LED to Green.sh` → `echo 0` (biru/hijau) dan memakai `.green`.
- DTB aktif memasang `heartbeat` di **GPIO17**, bukan GPIO77. `blue:heartbeat` memang aktif (`brightness` berganti 0/255), tetapi LED biru tidak terlihat.
- U-Boot DTB punya `heartbeat` GPIO17 + `battery_low` GPIO77 active-low.
- **Kesimpulan:** LED biru yang terlihat kemungkinan adalah **state low GPIO77** (bicolor), bukan GPIO17. GPIO17 bisa jadi LED terpisah di varian lain, tetapi belum terbukti di V30.

**Rekomendasi:** untuk DTB V30, pertahankan LED bicolor GPIO77 dan serahkan ke userspace; hapus/abaikan heartbeat GPIO17 kecuali skematik membuktikan ada LED terpisah. Untuk “biru berkedip”, gunakan service userspace yang toggle GPIO77 `out-low` ↔ `input/high-Z` (perlu uji apakah `direction=in` mematikan LED karena pull-down internal).

### 3.5 Storage / SD / eMMC / SPI

- `mmc0`: SD 64 GB, **150 MHz, 4-bit, SDR104, 1.8 V**.
- `vccio_sd` fixed 1.8 V; `vcc_sd` 3.0 V.
- U-Boot: `vccio_sd` 1.8–3.3, `vcc_sd` 3.3 → inisialisasi 3.3 V berhasil.
- Tidak ada eMMC (`dwmmc@ff390000` disabled).
- Tidak ada SPI NOR (`/proc/mtd` kosong).
- RTC `rk808-rtc` valid.

**Rekomendasi:** kembalikan `uboot_mode` dan `vcc_sd` 3.3 V; jangan menghapus `uboot_mode` karena kernel akan memaksa 1.8/3.0 saat init.

### 3.6 CPU / GPU / DMC / PVTM / Thermal

| Item | Nilai | Catatan |
|---|---|---|
| CPU OPP | 408–1512 MHz | policy max **1296 MHz** oleh `darkosen-oc` |
| CPU cap | `cpufreq_dt: darkosen-oc: policy->max set to 1296000 kHz` | 1512 tidak pernah dipakai |
| GPU | 400/480/520 MHz | `simple_ondemand` |
| DMC | 528/666/786 MHz | `dmc_ondemand`, 1155 transisi |
| PVTM | warning `failed to get rst` | normal; DTSI vendor tidak punya resets |
| OTP leakage | hanya `cpu_leakage=8` | GPU/DMC fallback `pvtm-volt-sel=1` |
| Thermal | soc 64,6 °C; gpu 62,9 °C | `thermal-cpufreq-0 cur=0` |

**DMC/DFI:** DMC probe (2,944 s) sebelum DFI siap, sehingga `devfreq-event` tidak terpasang. Saat resume: `rockchip-dmc dmc: failed to get dfi event`. DMC tetap bekerja (786 MHz, transisi aktif). Perbaikan: deferred probe/rebind DMC setelah DFI, atau driver fix; bukan perubahan DTB.

**CPU cap:** patch `darkosen-oc` membatasi policy ke 1296 meski OPP 1512 ada. Bukan DTB; dokumentasikan agar ekspektasi performa benar.

### 3.7 USB / WiFi / RTC

- OTG `ff300000`, host `ff340000/ff350000`, PHY `ff2c0000`.
- WiFi USB RTL8188ETV; `wlan0` UP dan terhubung ke SSID.
- MAC fallback `0c:c6:55:44:57:43`; `get_wifi_addr_vendor` gagal (normal).
- RTC `rk808-rtc`, `/dev/rtc0`.
- `rockchip_wifi_power` warning karena board memakai WiFi USB, bukan SDIO/RF-kill Rockchip.

### 3.8 GPIO / Pinctrl

- Total 128 pin; 29 punya owner; 69 tanpa klaim; 9 hanya pinctrl (tanpa gpiod owner).
- Pin penting:

| GPIO | Fungsi | Catatan |
|---|---|---|
| 3 | SD card detect | pull-up, low = kartu masuk |
| 10 | PMIC IRQ | pull-up, level low, IRQ 52 |
| 11 | DC detect | IRQ 53 |
| 17 | heartbeat DTB | aktif, LED belum terbukti |
| 77 | LED bicolor | high merah, low biru |
| 86 | HP detect | tidak berubah saat colok |
| 104/107/109 | amux B/A/EN | joystick mux |
| 110 | CD SDIO | debounce tidak didukung |
| 112 | DSI reset | active-low |
| 116 | speaker amp enable | **terbukti active-high** |

- GPIO69 ada di `btn-pins` tetapi tidak diminta driver (mux-only).
- GPIO110: `gpiod_set_debounce: missing set() or set_debounce()`; andalkan `card-detect-delay` 800 ms.
- GPIO509–511 = GPIO PMIC RK817.

**Rekomendasi:** tambahkan `spk-ctl-gpios` GPIO116; jangan memakai GPIO17 untuk LED tanpa verifikasi; audit GPIO69/509–511.

### 3.9 SARADC / Joystick

- Device `ff288000.saradc`, 6 kanal, `in_voltage_scale = 1.7578125 mV/LSB`.
- `io-channels = <&saradc 1>`, amux 4 kanal (`amux-a/b/en` GPIO107/104/109).
- 30 sampel saat stik diam:

| Kanal | Min | Max | Mean | Stdev | PP |
|---|---:|---:|---:|---:|---:|
| ch0 | 164 | 166 | 164.87 | 0.62 | 2 |
| **ch1 (stik)** | **503** | **508** | **505.07** | **0.93** | **5 LSB ≈ 8,8 mV** |
| ch2 | 452 | 470 | 460.07 | 4.34 | 18 LSB ≈ 31,6 mV |
| ch3 | 426 | 427 | 426.43 | 0.50 | 1 |
| ch4 | 418 | 419 | 418.60 | 0.49 | 1 |
| ch5 | 423 | 425 | 424.13 | 0.43 | 2 |

- ch1 stabil; offset -7 LSB dari center 512 ≈ -12,2 mV (masih jauh di bawah deadzone 384).
- ch2 noisy (pp 18 LSB); kemungkinan input mengambang/tidak terpakai, bukan stik.
- Amux saat idle: A=hi, B=hi, EN=lo → channel 3. `in_voltage1_raw` hanya menampilkan satu axis; axis lain di mux yang sama.
- Deadzone aktif 64; stok V30 384. Naikkan ke 384 untuk mengurangi drift.

### 3.10 Suspend / Resume

Siklus berhasil:

```
PM: suspend entry   08:39:10.519
PM: suspend of devices complete after 151.616 msecs
Suspended for 2.519 seconds
PM: resume of devices complete after 577.101 msecs
PM: suspend exit    08:39:14.618
```

| Komponen | Status | Bukti |
|---|---|---|
| DSI | **OK** | `final DSI-Link bandwidth: 384 x 4 Mbps`; `dclk_vopb 58 MHz`; tidak ada error |
| RK817 | **OK** | Tidak ada error `rk817/rk808` di window |
| MMC0 | **OK** | 400 kHz → 150 MHz; tidak ada I/O error |
| DMC | Warning | `failed to get dfi event`; tetap 786 MHz |
| Power domain | Warning | `pd_mmc_nand-supply`/`pd_sdcard-supply` lookup failed (opsional) |

Wake source: power key (`rk8xx_pwrkey_fall/rise` +2). Tidak ada error fatal.

### 3.11 Kernel Config & Modul

- `/proc/config.gz` tidak ada; `/boot/config*` tidak ada; symlink `build` menunjuk `/home/dev/Downloads/dArkOS/rg351` yang **missing**.
- `lsmod` total 12 modul; relevan: `gpio_keys`, `dwc2`, `8188eu`.
- Tidak ada modul `rk817`, `drm`, `panel`, `joypad`, `pwm` → semuanya built-in.
- `modules.builtin` memuat:
  - ROCKCHIP: `rockchip-cpufreq`, `rockchip-dfi`, `rockchip_dmc`, `rockchip-saradc`, `rockchip-io-domain`, `rockchip_thermal`.
  - RK817: `mfd/rk808`, `rk808-regulator`, `snd-soc-rk817`, `rtc-rk808`, `clk-rk808`.
  - DRM: `drm`, `drm_kms_helper`, `panel-simple`, `dw-mipi-dsi`, `rockchipdrm`, `rockchip_vop_reg`.
  - JOYPAD: `odroidgo3-joypad`, `odroidgo2-joypad`.
  - PWM: `pwm-rockchip`, `pwm_bl`, `pwm-regulator`.

**Implikasi:** driver yang dibutuhkan sudah built-in; tidak perlu menambah modul. Konfigurasi tidak bisa diverifikasi dari config, tetapi `/sys/bus/platform/drivers` menunjukkan driver aktif.

### 3.12 Memory & U-Boot DTB

- U-Boot DTB **tidak punya `/memory`**; kernel DTB juga tidak. U-Boot meng-inject saat boot.
- Runtime:

```
00200000-083fffff : System RAM   (2–132 MiB)
0a200000-3fffffff : System RAM   (162 MiB–1 GiB)
```

- Hole 30 MiB (0x08400000–0x0a1fffff) untuk OP-TEE/ATF; node `firmware/optee` ada.
- `MemTotal = 916.908 kB`.
- `reserved-memory`: `drm-logo@0` (size 0) + `ramoops@0x110000` size `0xf0000` (960 KiB).
- U-Boot DTB identik dengan stok V30; `vccio_sd` 1.8–3.3, `vcc_sd` 3.3, panel 78 Hz.

---

## 4. Data Pendukung Ringkas

### 4.1 Panel

| Item | Nilai |
|---|---|
| Controller | NV3051D/NV3052 |
| Resolusi | 640×480, 52×70 mm |
| DSI | 4 lane, RGB888, `flags=0x0a03` |
| Init | 763 byte / 153 perintah; `0x11` delay 200 ms, `0x29` delay 20 ms |
| Reset | GPIO112 active-low |
| Supply | `vcc_lcd` 2.8 V, `vcc_backlight` 3.3 V |
| Backlight | PWM1, 62.745 ns ≈ 15,94 kHz, 161 level |

### 4.2 Regulator

| Rail | Nilai | Catatan |
|---|---|---|
| `vdd_logic` | 950–1150 mV, 1050 | DMC/GPU |
| `vdd_arm` | 950–1350 mV, 1350 | tanpa DVS |
| `vcc_ddr` | 500 mV readback | artefak FB |
| `vcc_sd` | 3000 mV | stok 3.3 V |
| `vccio_sd` | 1800 mV fixed | stok + uboot_mode |
| `vcc_lcd` | 2800 mV | panel |
| `vcc_backlight` | 3300 mV | backlight |
| `boost` | 5000 mV | OTG |

### 4.3 SARADC

| Kanal | Mean | Stdev | PP |
|---|---:|---:|---:|
| ch1 stik | 505.07 | 0.93 | 5 LSB |
| ch2 | 460.07 | 4.34 | 18 LSB |

### 4.4 Suspend/resume

| Metrik | Nilai |
|---|---|
| Suspend devices | 151.616 ms |
| Resume devices | 577.101 ms |
| Durasi tidur | 2.519 s |
| Wake source | power key |
| Error fatal | tidak ada |

---

## 5. Rekomendasi DTB V30

### 5.1 P0 — wajib

1. **Panel 60 Hz** (29 MHz) atau 78 Hz hanya jika tervalidasi. Ganti compatible menjadi `simple-panel-dsi`.
2. **Speaker amp**: tambahkan ke node codec RK817:
   ```dts
   use-ext-amplifier;
   spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>;  /* GPIO116 */
   spk-mute-delay-ms = <50>;
   ```
3. **Hapus routing audio**:
   ```dts
   /delete-property/ simple-audio-card,routing;
   ```
4. **Baterai**: `power_off_thresd = <3300>`, OCV curve stok V30 (3300–4046 mV).

### 5.2 P1 — stabilitas

5. **SD**: kembalikan `vcc_sd` 3.3 V dan `uboot_mode`/`regulator-uboot-*` pada LDO5/LDO6.
6. **DMC/DFI**: perbaiki urutan probe (deferred/rebind); bukan DT.
7. **Deadzone joypad**: 384 (stok) atau minimal 256.

### 5.3 P2 — kualitas

8. **LED**: pertahankan bicolor GPIO77; heartbeat GPIO17 hanya jika LED terpisah terbukti. Untuk biru berkedip, gunakan service userspace toggle `out-low` ↔ `input/high-Z`.
9. **HP detect**: cari pin detect sebenarnya (GPIO86 tidak berubah); sampai itu, pertahankan `SPK_HP`.
10. **USB psy unit**: normalisasi 4200/2000 → 4200000/2000000 di userspace.
11. **GPIO69/509–511**: audit.

### 5.4 Contoh fragmen DTB (referensi)

```dts
/* Panel 60 Hz */
&dsi {
    panel@0 {
        compatible = "simple-panel-dsi";
        backlight = <&backlight>;
        backlight-supply = <&vcc_backlight>;
        power-supply = <&vcc_lcd>;
        reset-gpios = <&gpio3 RK_PC0 GPIO_ACTIVE_LOW>;
        dsi,flags = <0x0a03>;
        dsi,format = <MIPI_DSI_FMT_RGB888>;
        dsi,lanes = <4>;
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

/* Audio */
&rk817_sound {
    /delete-property/ simple-audio-card,routing;
};
&rk817_codec {
    use-ext-amplifier;
    spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>;
    spk-mute-delay-ms = <50>;
};

/* Baterai */
&battery {
    power_off_thresd = <3300>;
};

/* SD */
&vccio_sd {
    uboot_mode;
    regulator-uboot-min-microvolt = <1800000>;
    regulator-uboot-max-microvolt = <3300000>;
};
&vcc_sd {
    regulator-min-microvolt = <1800000>;
    regulator-max-microvolt = <3300000>;
    uboot_mode;
    regulator-uboot-min-microvolt = <1800000>;
    regulator-uboot-max-microvolt = <3300000>;
};
```

> Label node (`rk817_sound`, `rk817_codec`, `battery`, `vccio_sd`, `vcc_sd`) harus dicocokkan dengan DTS sumber; fragmen ini referensi, bukan patch siap-tempel.

---

## 6. Checklist Validasi

```bash
# Panel
cat /sys/class/drm/card0-DSI-1/modes          # expect 640x480p60
sudo cat /sys/kernel/debug/dri/0/summary

# Audio speaker
dmesg | grep -i 'spk-ctl\|Failed to add route'
amixer -c 0 cget numid=1
speaker-test -c 2 -t sine -l 1 -D plughw:0,0
sudo grep -E 'gpio-116' /sys/kernel/debug/gpio

# Headphone
amixer -c 0 cget numid=5
sudo grep 'gpio-86' /sys/kernel/debug/gpio
evtest /dev/input/event1

# SD
sudo cat /sys/kernel/debug/mmc0/ios
grep -E 'vccio_sd|vcc_sd' /sys/kernel/debug/regulator/regulator_summary

# Battery
cat /sys/class/power_supply/battery/uevent

# Suspend/resume
sudo dmesg | grep -E 'PM: suspend|PM: resume|dsi|rk817|mmc0'

# SARADC
cat /sys/bus/iio/devices/iio:device0/in_voltage1_raw

# DMC
cat /sys/class/devfreq/dmc/cur_freq
cat /sys/class/devfreq/dmc/trans_stat
```

---

## 7. Lampiran — Berkas & Log

| Berkas | Isi |
|---|---|
| `/home/ark/rk3326-r36s-v30-audit.md` | audit lengkap + deep dive |
| `/home/ark/r36s-v30-hardware-reference.md` | power rails, GPIO map, panel |
| `/tmp/stock_v30.dts` | decompile DTB stok V30 |
| `/tmp/stock_v30_nodes.dts` | node joypad/backlight/battery/reserved-memory/LDO5/LDO6 |
| `/tmp/opencode/fdt.dts` | decompile DTB aktif |
| `/tmp/opencode/clk_summary_filtered.txt` | snapshot clock vop/dsi/mmc/i2s/ddr |
| `/tmp/opencode/wakeup_sources.txt` | snapshot wakeup sources |
| `/tmp/opencode/audio_gpio116_test2.log` | uji speaker + GPIO116 |
| `/tmp/opencode/hpjack_test2.log` | monitor Headphone Jack/GPIO86 |
| `/tmp/opencode/hp_gpio_scan.log` | scan semua GPIO saat colok/cabut |
| `/tmp/opencode/evtest_hp.log` | evtest event1 |
| `/tmp/opencode/suspend_window.txt` | window suspend→resume |
| `/tmp/opencode/dmesg_after_resume.txt` | 50 baris terakhir setelah resume |
| `/tmp/opencode/saradc_samples.txt` | 30 sampel SARADC |

### Referensi

- `icefirex/nixos-r36s` — DTS mainline R36S, NV3051D, 29 MHz.
- `immo2n/R36S-K36-DTB-PATCH` — patch DTB varian R36S.
- `lcdyk0517/arkos4clone` issue #530 — varian panel/clone.
- `rocknix.org` — catatan hardware R35S/R36S.
- `southoz/dArkOSRE-R36` wiki — elemen DTB RK817.
- Vendor `px30.dtsi` (rockchip-linux/kernel, develop-4.4) — PVTM tanpa resets, OTP hanya `cpu_leakage`.

---

*Laporan ini disusun read-only. Semua perubahan DTB sebaiknya diuji di SD cadangan sebelum ditulis ke perangkat utama.*

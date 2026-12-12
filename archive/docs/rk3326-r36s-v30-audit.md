# Audit Perangkat Keras & Device Tree — R36S V30 (RK3326)

**Perangkat:** Game Console R36S V30, PCB lot 2603, tanggal board 2025-11-18
**SoC:** Rockchip RK3326 (4× Cortex-A35, Mali-G31 MP2)
**Kernel:** Linux 4.4.189 aarch64 (vendor Rockchip)
**Distro:** Debian 13, root btrfs di kartu SD 64 GB
**Model DTB aktif:** `Game Console R36S V30 (2025-11-18, PCB lot 2603)`
**Compatible aktif:** `rockchip,rk3326-r36s-linux`, `gameconsole,r36s-v30`, `rockchip,rk3326`

> Dokumen ini disusun **read-only** dari `dmesg`, `/proc`, `sysfs`, `debugfs`, dan dekompilasi FDT (`dtc -I dtb -O dts`). Tidak ada berkas sistem yang diubah. Setiap klaim diberi penanda **[terverifikasi]** (terlihat langsung di log/sysfs/DT) atau **[inferensi]** (kesimpulan dari pola, perlu diukur/diuji).
>
> **Revisi 2 (deep dive):** menambahkan Bagian 16 dan mengoreksi beberapa temuan awal — panel sebenarnya **NV3051D**, LED fisik di **GPIO77**, routing audio gagal total, PVTM/DMC bukan kerusakan, dan CPU dibatasi 1296 MHz oleh patch `darkosen-oc`.
>
> **Referensi tabel lengkap:** `r36s-v30-hardware-reference.md` — power rails, GPIO map 128 pin, dan panel (timing/init/supply).

---

## 1. Ringkasan Eksekutif

Secara fungsional perangkat **boot dan berjalan normal**: semua driver inti akhirnya ter-bind, display menyala, audio codec terdaftar, baterai terbaca, WiFi USB aktif. Namun audit menemukan beberapa kelas masalah yang relevan untuk desain/validasi DTB:

1. **DTB yang benar-benar dipakai bukan DTB stok V30.** DTB aktif tidak identik dengan satu pun file di `/boot/dtb`. Ia adalah varian hasil kustomisasi (kemungkinan campuran timing panel `rg351mp-kernel` + relabel V30). Ini akar dari beberapa anomali di bawah.
2. **Panel di-overclock ke ±78,2 Hz**, bukan 60 Hz. Timing aktif (58 MHz, porch 300/200/300) identik dengan varian `rg351mp-kernel`, sementara DTB stok V30 memakai 29 MHz / 59,94 Hz. Layar tetap tampil, tetapi margin timing dan konsumsi daya berubah.
3. **Compatible panel menyesatkan**: `elida,kd35t133` adalah driver panel **320×480**, sedangkan panel ini 640×480 dengan init sequence **NV3051D/NV3052** (ArkOS Panel 4), bukan ST7701. Di kernel vendor ini tidak berbahaya karena driver yang match hanya fallback `simple-panel-dsi` (satu-satunya compatible panel di `Image`), tetapi berbahaya untuk porting mainline/U-Boot.
4. **LED fisik ada di GPIO77, bukan GPIO17.** Userspace ArkOS (`batt_led.service`, `fix_power_led`, `Change LED to Red/Green.sh`) memakai `/sys/class/gpio/gpio77` (1=merah, 0=hijau), dan DTB stok V30 juga memakai GPIO77. DTB aktif justru memasang `heartbeat` di **GPIO17**; GPIO77 lalu diekspor userspace. `EBUSY (-16)` berasal dari **dua service** yang sama-sama mengekspor 77 (`fix-power-led.service` dan `351mp.service`), bukan konflik driver.
5. **Audio: routing simple-audio-card gagal total.** dmesg eksplisit: `no sink widget found for MIC_IN`, `no source widget found for HPOL/HPOR`, dan `Failed to add route ...`. Codec RK817 vendor ini **tidak punya DAPM widget analog** (hanya kcontrol kustom), jadi `simple-audio-card,routing` harus dihapus, bukan diganti nama. Selain itu DTB aktif menghapus `use-ext-amplifier` + `spk-mute-delay-ms` milik stok V30.
6. **RK817 tanpa DVS**, `vdd_arm` efektif 1350 mV. `vcc_ddr` 500 mV adalah artefak **DCDC3 feedback mode** (`support dcdc3 fb mode:-22`) — bukan bukti rail DDR rusak.
7. **Warning PVTM adalah normal di SoC ini.** Bahkan DTSI vendor Rockchip untuk PX30/RK3326 tidak mendefinisikan `resets` pada `pmu-pvtm`/`pvtm`, sehingga `failed to get rst 0 pmu/core` selalu muncul. OTP hanya menyediakan `cpu_leakage`; `gpu_leakage`/`ddr_leakage` tidak ada, jadi Mali/DMC jatuh ke `pvtm-volt-sel=1`. CPU tetap membaca leakage (`leakage=8`).
8. **DMC sebenarnya bekerja**, bukan mati: frekuensi 528/666/786 MHz, governor `dmc_ondemand`, dan `trans_stat` menunjukkan 271 transisi ke 786 MHz. Masalahnya adalah **race probe**: DMC probe (2,944 s) sebelum DFI siap, sehingga `devfreq-event` tidak terpasang; ditambah `failed to get vop bandwidth`.
9. **CPU praktis dibatasi 1296 MHz**, meski cmdline `max_cpufreq=1512` dan OPP 1512 ada. Patch kustom `darkosen-oc` menulis `policy->max set to 1296000 kHz (dtb ceiling 1512000 kHz)`. Jadi 1512 tidak pernah dipakai.

Tidak ada driver yang **gagal permanen** (final probe failure). Yang ada adalah: deferred-then-recovered (DSI/panel), bind-degraded (vcodec, DMC-DFI), warning normal (PVTM/leakage), dan kepemilikan GPIO userspace yang disengaja.

---

## 2. Lingkup & Metodologi

Yang diperiksa:

| Sumber | Isi |
|---|---|
| `dmesg` (1819 baris) | urutan probe, deferred probe, error regulator/clock/GPIO |
| `/proc/device-tree` + `dtc` | FDT aktif dan seluruh DTB di `/boot/dtb` |
| `/sys/kernel/debug/gpio` | pemilik tiap GPIO |
| `pinctrl-pinmux`, `pinconf-pins`, `pinctrl-handles` | 128 pin, peta mux & konfigurasi |
| `regulator_summary` | seluruh rail & konsumen |
| `power_supply/*/uevent` | baterai, charger, USB |
| `/proc/interrupts` | domain IRQ PMIC vs debug |
| `/sys/kernel/debug/asoc/.../dapm` | topologi audio |
| `/sys/kernel/debug/regmap/0-0020` | register RK817 |

Klasifikasi status probe yang dipakai:

- **Bound** — driver ter-bind dan berfungsi.
- **Deferred → recovered** — sempat `-EPROBE_DEFER (-517)`, lalu sukses.
- **Bound tapi degraded** — ter-bind tetapi ada fitur yang gagal (clock/reset/regulator opsional).
- **Final failure** — tidak pernah ter-bind (tidak ditemukan di perangkat ini).

---

## 3. Inventaris Perangkat Keras & Sistem

### 3.1 Ringkasan platform

| Komponen | Terdeteksi | Catatan |
|---|---|---|
| SoC | RK3326 | 4× A35, Mali-G31 MP2 |
| RAM | 895 MB terlihat (~1 GB DDR3L) | sebagian dipakai reserved CMA |
| Penyimpanan | SD 64 GB `mmcblk0` tipe SD | p1 vfat `/boot`, p2 btrfs `/`, p3 exfat `/roms` |
| eMMC | **tidak ada** | `dwmmc@ff390000` (eMMC) `disabled` |
| Slot SDIO/mmc1 | `ff380000` init, tanpa kartu | dipakai WiFi? Tidak — WiFi via USB |
| WiFi | USB `0bda:0179` RTL8188ETV | driver `rtl8188eu` |
| Panel | 3.5" 640×480 IPS DSI, 4 lane | controller NV3051D/NV3052 |
| PMIC | RK817 (`Pmic Chip id: 0x8170`) | charger + fuel gauge + codec + RTC |
| Codec | `rockchip,rk817-codec` | I2S1 2ch, MCLK dari `&cru` |
| Tombol | `gpio-keys` + `odroidgo3-joypad` (amux 4 kanal) | ADC SARADC ch1 |
| LED | `gpio-leds` heartbeat (aktif) | GPIO0 RK_PC1 = GPIO17 |
| Getaran | PWM (rumble) via joypad `pwms` | PWM channel 0 |

### 3.2 Bukti storage & boot

- Cmdline: `root=/dev/mmcblk0p2 rootwait rw ... max_cpufreq=1512 boot_cpufreq=1296`
- `boot.ini` memuat `Image`, `uInitrd`, `rk3326-r36s-linux.dtb` dari `mmc 1:1`.
- Root FS btrfs, zram swap.
- **Tidak ada eMMC**: node `dwmmc@ff390000` berstatus `disabled`; semua varian R36S memang tanpa eMMC.

### 3.3 WiFi

- `rtl8188eu` atas USB `0bda:0179`.
- Saat boot: pembacaan MAC gagal, lalu firmware melakukan reset 8051 (`bFWReady == _FALSE call reset 8051`). **[terverifikasi]** Ini umum pada RTL8188ETV dan biasanya sembuh setelah firmware load; tidak terkait DTB.

---

## 4. Status Probe Driver

Tidak ada **final probe failure**. Tabel berikut memisahkan kondisi sebenarnya.

| Driver / node | Status | Bukti / Catatan |
|---|---|---|
| `dw-mipi-dsi` (`ff450000.dsi`) | Deferred → recovered | `-517` dua kali, sukses ±3,09 s setelah panel/regulator siap |
| `panel@0` (`simple-panel-dsi`) | Deferred → recovered | ikut DSI, butuh `vcc_lcd`/`vcc_backlight` |
| `vop` (`ff460000`) | Bound | display path normal |
| `mali` (`ff400000.gpu`) | Sempat gagal regulator → bound `mali0` | `vdd_logic` device-link `-17` = EEXIST (benign) |
| `rockchip-dmc` | Bound, bekerja (ada race DFI) | scaling 528/666/786 nyata; `devfreq-event : dfi` gagal karena probe lebih dulu |
| `rockchip-pvtm` (pmu & core) | Bound (warning normal) | `failed to get rst` normal: DTSI vendor tidak punya resets |
| `rockchip-dfi` | Bound (terlambat) | `ff610000.dfi` bound setelah DMC probe |
| `rk-vcodec vpu_combo` | Bound tapi degraded | `failed on clk_get clk_cabac`, `no vcodec-supply`, tapi `init success`; `/dev/vpu_service` ada |
| `rk817` (PMIC) | Bound | `Pmic Chip id: 0x8170`, reset mode 0/1 |
| `rk817-codec` | Bound, routing gagal | semua `simple-audio-card,routing` ditolak; kcontrol kustom tetap ada |
| `rtl8188eu`/`rtl8188fu` | Bound, wlan0 UP | MAC fallback `0c:c6:55:44:57:43`, terhubung ke SSID |
| `dwmmc` eMMC | Disabled (by DT) | memang tidak ada eMMC |
| `mmc1` (`ff380000`) | Init, no card | tidak ada kartu di slot itu |

**Kesimpulan:** keluhan "driver gagal probe" sebenarnya adalah (a) deferred yang pulih, (b) bind-degraded karena resource opsional, (c) warning normal SoC (PVTM/leakage), dan (d) kepemilikan GPIO userspace yang disengaja. Tidak ada yang perlu di-*blacklist*.

---

## 5. Analisis GPIO & Pinctrl

### 5.1 Statistik pinctrl **[terverifikasi]**

- Total pin: **128**
- Diklaim oleh fungsi (mux): **59**
- Benar-benar tanpa klaim: **69**
- Dimiliki GPIO tetapi mux belum diklaim: **9**

### 5.2 Temuan penting

| GPIO | Label / pemilik | Temuan | Dampak |
|---|---|---|---|
| **GPIO77** (`gpio2 RK_PB5`) | userspace `sysfs`, out hi | **LED fisik sebenarnya** (stok V30 `led-gpio`, skrip ArkOS 1=merah/0=hijau); diekspor dua service → `EBUSY -16` benign | LED dikontrol userspace, bukan DTB |
| **GPIO17** (`gpio0 RK_PC1`) | `blue:heartbeat`, label `"?"` | DTB aktif memasang heartbeat di sini; stok V30 tidak mengonfigurasi pin ini. Di varian lain pin ini dipakai `bat_low_gpio` | Kemungkinan pin salah / tanpa LED fisik |
| **GPIO86** (`gpio2 RK_PC6`) | `Headphone detection` | Diklaim kernel; node sysfs ada tanpa `direction` | Normal, tapi jangan diekspor userspace |
| **GPIO3** & **GPIO110** | keduanya `"cd"` | Dua card-detect tanpa `cd-debounce` | Risiko bouncing/polling ganda |
| **GPIO69** | mux ke `joypad btn-pins` | Ada di grup pinctrl tetapi **tidak diklaim** konsumen | Pin mux "menggantung"; cek apakah memang tak terpakai |
| **GPIO509–511** | unclaimed | Tidak dipakai DT | Bisa jadi pin cadangan/debug |

### 5.3 Akar masalah GPIO77 (penting untuk DTB)

DTB **stok V30**:

```dts
gpio_leds {
    compatible = "gpio-leds";
    led-gpio = <&gpio2 RK_PB5 GPIO_ACTIVE_HIGH>;   /* = GPIO77 */
    led-high-color = "red";
    led-low-color  = "blue";
};
```

DTB **aktif**:

```dts
gpio_leds {
    compatible = "gpio-leds";
    pinctrl-names = "led_pins";
    pinctrl-0 = <&led_pins>;
    heartbeat {
        label = "blue:heartbeat";
        gpios = <&gpio0 RK_PC1 GPIO_ACTIVE_HIGH>;  /* = GPIO17 */
        linux,default-trigger = "heartbeat";
    };
};
```

**Bukti kuat bahwa LED fisik ada di GPIO77** (bukan GPIO17) — semuanya **[terverifikasi]** dari sistem:

- `/usr/local/bin/Change LED to Red.sh`: `echo 77 > /sys/class/gpio/export`, lalu `echo 1 > .../gpio77/value` (merah).
- `/usr/local/bin/Change LED to Green.sh`: idem, `echo 0 > .../gpio77/value` (hijau).
- `/usr/local/bin/batt_life_warning.py` (dijalankan `batt_led.service`): membaca/menulis `/sys/class/gpio/gpio77/value` untuk peringatan baterai.
- `/usr/local/bin/fix_power_led` (dipanggil **dua** service: `fix-power-led.service` dan `351mp.service`): `echo 77 > export; echo 1 > value`.

Karena dua service memanggil `fix_power_led`, ekspor kedua menghasilkan `gpio-77 (sysfs): gpiod_request: status -16` di dmesg. Ini **benign** karena `fix_power_led` memakai `2>/dev/null || true`.

Sebaliknya, GPIO17 hanya dipakai oleh node `heartbeat` buatan DTB aktif. Stok V30 tidak mengonfigurasi GPIO17 sama sekali; beberapa DTB varian lain (`R36S-V12 Variant 2`, `G80C-MB`) justru memakai GPIO17 sebagai **`bat_low_gpio`**. Jadi ada dua kemungkinan:

1. GPIO17 tidak terhubung ke LED apa pun → heartbeat tidak terlihat, dan LED tetap dikendalikan userspace via GPIO77. **(paling mungkin)**
2. GPIO17 terhubung ke sinyal PMIC `BAT_LOW` → mengonfigurasinya sebagai output dapat menimbulkan konflik pin. **(perlu verifikasi skematik)**

**Solusi:** hapus node `heartbeat` di GPIO17 dari DTB, dan biarkan LED ditangani userspace di GPIO77 (atau pindahkan heartbeat ke GPIO77 bila ingin dikontrol kernel). Bersihkan juga `bat_low_gpio` yang menunjuk GPIO77 agar tidak membingungkan.

> Catatan: label `"?"` pada GPIO17 di `debugfs/gpio` bukan indikasi driver gagal; itu hanya label descriptor yang tidak terbaca konsisten oleh tool vendor.

### 5.4 Grup pinctrl relevan (aktif)

- `leds/led-pins`: `gpio0 RK_PC1 mux 0` (GPIO17)
- `btns/btn-pins`: 22 pin tombol + joypad (bank1/bank2/bank3)
- `i2s1-2ch-*`: mclk/sclk/lrck/sdi/sdo di bank2 (RK_PC/PD)
- `pmic/pmic_int`, `pmic-sleep`, `pmic-power-off`, `pmic-reset`
- `pwm2/pwm2-pin`, `pwm3/pwm3-pin` (backlight & buzzer/rumble)
- `sdmmc`, `sdio`, `uart2` (console)

**Rekomendasi:** tambahkan `cd-debounce` pada node card-detect, dan audit apakah GPIO69 memang harus dipertahankan di `btn-pins`.

---

## 6. Analisis Panel DSI (paling kritis)

### 6.1 Node aktif **[terverifikasi dari FDT]**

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
        power-supply = <&vcc_lcd>;             /* 2.8 V */
        reset-gpios = <&gpio3 RK_PC0 GPIO_ACTIVE_LOW>;  /* GPIO112 */
        dsi,flags = <0x0a03>;
        dsi,format = <MIPI_DSI_FMT_RGB888>;
        dsi,lanes = <4>;
        /* panel-init-sequence: NV3051D/NV3052, 153 perintah, hash b574da72 */
    };
};
```

Bukti runtime dari `debugfs/dri/0/summary` **[terverifikasi]**:

```
VOP [ff460000.vop]: ACTIVE
  Connector: DSI
  Display mode: 640x480p78
  clk[58000] real_clk[58000] type[8] flag[8000000a]
  H: 640 940 1140 1440
  V: 480 497 502 515
```

`clk[58000]` = 58 MHz, dan `H/V` menunjukkan porch 300/200/300 dan 17/5/13 — persis timing overclock. Mode DRM-nya bahkan dinamai `640x480p78`, jadi ini bukan sekadar hitungan: kernel memang menjalankan panel di 78 Hz.

### 6.2 Perbandingan timing: aktif vs stok V30

| Parameter | DTB aktif | Stok V30 | rg351mp-kernel |
|---|---|---|---|
| clock-frequency | **58.000.000** | 29.000.000 | 58.000.000 |
| hactive × vactive | 640×480 | 640×480 | 640×480 |
| hfront/hsync/hback | **300 / 200 / 300** | 46 / 2 / 44 | 300 / 200 / 300 |
| vfront/vsync/vback | **17 / 5 / 13** | 165 / 2 / 14 | 17 / 5 / 13 |
| Refresh (hitung) | **≈78,2 Hz** | ≈59,94 Hz | ≈78,2 Hz |
| Init sequence hash | b574da72 | b574da72 | b574da72 |

**Temuan:** DTB aktif memakai timing yang identik dengan `R36S-V22 .../rg351mp-kernel.dtb`, bukan timing stok V30. Artinya panel **di-overclock ~30%** (78 Hz) atau setidaknya dijalankan di luar spesifikasi 60 Hz. Panel masih menampilkan gambar, tetapi:

- risiko *tearing* / ketidakstabilan pada unit tertentu,
- konsumsi daya & panas panel naik,
- beberapa panel varian R36S hanya stabil di 60 Hz.

### 6.3 Mismatch compatible — panel sebenarnya NV3051D/NV3052

- `elida,kd35t133` adalah driver panel **320×480** (lihat `DRM_PANEL_ELIDA_KD35T133`: “KD35T133 controller for 320×480 LCD panels”).
- Init sequence di DT (`0xFF 0x30`, `0xFF 0x52`, `0xFF 0x01`, `0xE3 0x00`, `0x25 0x10`, `0x28 0x6F`, `0x29 0x01`, `0x2A 0xDF`, …, lalu BK2 `0xFF 0x30/0x52/0x02`, BK3 `…/0x03`) adalah pola **NV3051D/NV3052**, bukan ST7701. Ini sama persis dengan “NV3051D init sequence (ArkOS Panel 4)” yang dipakai DTS mainline `icefirex/nixos-r36s`.
- Di kernel vendor ini, satu-satunya compatible panel yang ada di `Image` adalah `simple-panel-dsi` (hasil `strings /boot/Image`), sehingga compatible pertama **tidak pernah match** dan tidak berbahaya di sini. Tetapi di mainline/U-Boot, `elida,kd35t133` bisa memilih driver 320×480 yang salah.

**Rekomendasi DTB:**

```dts
panel@0 {
    /* jangan sebut kd35t133; gunakan compatible generik atau NV3051D */
    compatible = "simple-panel-dsi";
    /* bila porting ke ROCKNIX/mainline: */
    /* compatible = "rocknix,generic-dsi"; */
};
```

> Catatan: NV3051D pada panel R36S adalah panel 640×480 60 Hz. Sequence yang ada sudah menyertakan `0x11` (sleep out) dengan delay 200 ms dan `0x29` (display on) dengan delay 20 ms — total 153 perintah DCS.

### 6.4 Hal yang belum ada / perlu diverifikasi di node panel

- **`enable-gpios` tidak ada.** Mainline R36S juga tidak memakainya, jadi kemungkinan memang tidak diperlukan. Jangan tambahkan tanpa skematik.
- **`init-delay-ms` / `prepare-delay-ms`** sudah ada (`init-delay-ms=20`, `prepare-delay-ms=20`, `enable-delay-ms=120`); cocokkan dengan datasheet NV3051D bila ada masalah saat cold boot.
- **`dsi,flags = 0x0a03`** = mode video + burst + EOT packet + HSE. Pastikan panel stabil pada mode ini; bila ada flicker, coba non-burst.
- **Bitrate DSI:** 58 MHz × 24 bpp / 4 lane = **348 Mbps/lane**. Pada 29 MHz menjadi 174 Mbps/lane.

### 6.5 Rekomendasi timing 60 Hz (bila ingin kembali ke spesifikasi)

```dts
display-timings {
    native-mode = <&timing0>;
    timing0: timing0 {
        clock-frequency = <29000000>;
        hactive = <640>;  vactive = <480>;
        hfront-porch = <46>; hsync-len = <2>; hback-porch = <44>;
        vfront-porch = <165>; vsync-len = <2>; vback-porch = <14>;
        hsync-active = <0>; vsync-active = <0>;
        de-active = <0>; pixelclk-active = <1>;
    };
};
```

Gunakan timing 60 Hz sebagai baseline validasi, lalu uji 78 Hz hanya jika panel memang toleran.

---

## 7. Analisis PMIC RK817

### 7.1 Identifikasi & DVS **[terverifikasi dari dmesg]**

```
rk808 0-0020: Pmic Chip id: 0x8170
of_get_named_gpiod_flags: can't parse 'dvs-gpios' ... pmic@20
of_get_named_gpiod_flags: can't parse 'dvs-gpio'  ... pmic@20
```

- **Tidak ada DVS0/DVS1 GPIO** → `vdd_arm` tidak diatur lewat pin DVS; nilai efektif **fixed ~1350 mV**.
- Ini normal untuk banyak R36S (DVFS CPU dibatasi), tetapi berarti OPP tinggi tidak akan menaikkan tegangan secara adaptif. Jangan mengaktifkan OPP >1416/1512 tanpa memastikan rail aman.

### 7.2 Peta regulator (aktif)

| Rail | min | max | Sifat |
|---|---|---|---|
| `vdd_logic` | 950 mV | 1150 mV | always-on, boot-on |
| `vdd_arm` | 950 mV | 1400 mV | always-on (efektif 1350) |
| `vcc_ddr` | — | — | always-on (baca 500 mV, **curiga**) |
| `vcc_3v3` | 3300 | 3300 | fixed |
| `vcc_1v0` | 1000 | 1000 | fixed |
| `vcc1v8_soc` | 1800 | 1800 | fixed |
| `vcc1v0_soc` | — | — | fixed |
| `vcc3v3_pmu` | — | — | PMU IO |
| `vccio_sd` | — | — | SD IO |
| `vcc_sd` | — | — | SD card |
| `vcc_backlight` | 3300 | 3300 | panel backlight |
| `vcc_lcd` | 2800 | 2800 | panel analog |
| `vcc_wifi` | — | — | USB WiFi |
| `boost` | — | — | 5 V boost |
| `otg_switch` | — | — | OTG VBUS |
| `vcc3v8_sys` | 3800 | 3800 | rail sistem baterai |

### 7.3 Anomali `vcc_ddr`

```
vcc_ddr: 500 mV, min/max = 0
support dcdc3 fb mode: -22
```

- Pembacaan 500 mV **tidak masuk akal** untuk DDR3L (butuh ~1,35 V). Kemungkinan: (a) DCDC3 diatur lewat feedback eksternal/hardware, (b) driver salah membaca, atau (c) rail memang dimatikan saat idle.
- **Jangan** menyimpulkan kerusakan dari sysfs. Verifikasi dengan multimeter/scope di titik uji DDR sebelum mengubah DT.

### 7.4 Baterai & charger

Node baterai **aktif** (perhatikan: berbeda dari stok V30):

```dts
battery {
    compatible = "rk817,battery";              /* stok V30 menambah "rk817_fg" (inert: driver tidak ada) */
    ocv_table = <... 21 titik 3165..4000 mV ...>;
    design_capacity = <3380>;                  /* mAh */
    design_qmax     = <3718>;
    power_off_thresd = <3000>;                 /* stok V30: 3300 */
    virtual_power = <0>;
};

charger {
    compatible = "rk817,charger";
    max_input_current = <1500>;  max_chrg_current = <2000>;
    max_chrg_voltage = <4200>;   chrg_finish_cur  = <52>;
    dc_det_gpio  = <&gpio0 RK_PB3 GPIO_ACTIVE_HIGH>;
    bat_low_gpio = <&gpio2 RK_PD5 GPIO_ACTIVE_HIGH>;
};
```

Status saat audit **[terverifikasi]**:

| Properti | Nilai | Catatan |
|---|---|---|
| status | Discharging | tidak di charger |
| voltage_now | ~3,718 V | wajar |
| current_now | −0,50 A | beban sistem |
| capacity | 59 % | |
| `charge_counter` | **0** | tidak dihitung (driver/FG mode) |
| `charge_full` | 3.380.000 µAh | = 3380 mAh |

Properti yang **hilang** dan memicu warning driver:
`fb_temperature`, `energy_mode`, `zero_reserve_dsoc` (battery) dan `power_dc2otg`, `otg5v_suspend_enable` (charger).

**Rekomendasi:**
- `"rk817_fg"` **tidak berguna** di kernel ini (driver tidak ada di `Image`); jangan mengandalkannya untuk `charge_counter`.
- Properti `fb_temperature`/`energy_mode`/`zero_reserve_dsoc` tidak ada di semua DTB R36S; menambahkannya butuh nilai desain baterai, bukan asal salin.
- `power_off_thresd` aktif 3000 mV lebih agresif dari stok 3300 mV → risiko mati mendadak saat beban tinggi. Set 3300–3400 mV untuk keamanan.
- OCV curve aktif mulai 3165 mV (stok 3300 mV); selaraskan agar 0% tidak jauh di bawah cutoff.

### 7.5 Bug satuan `power_supply` USB

| psy | VOLTAGE_MAX | CURRENT_MAX | Satuan benar |
|---|---|---|---|
| `usb` | **4200** | **2000** | harus µV/µA → 4.200.000 / 2.000.000 |
| `ac` | 4.200.000 | 2.000.000 | sudah benar |

`usb` melaporkan dalam mV/mA sementara `ac` dalam µV/µA → **inkonsistensi 1000×**. Ini bug driver (bukan DT), tetapi penting bila ada daemon yang membaca `usb` untuk logika charging.

### 7.6 IRQ PMIC

- IRQ **170** bernama `debug-signal`, **bukan** PMIC.
- IRQ PMIC sebenarnya ada di domain **gpio0-10** (`rk817` domain 173–182).
- Jangan salah men-debug "PMIC IRQ hilang" hanya karena IRQ 170.

---

## 8. Analisis Audio (RK817 codec)

### 8.1 Konfigurasi aktif

```dts
rk817-sound {
    compatible = "simple-audio-card";
    simple-audio-card,format = "i2s";
    simple-audio-card,name = "rockchip,rk817-codec";
    simple-audio-card,mclk-fs = <256>;
    simple-audio-card,widgets =
        "Microphone", "Mic Jack",
        "Headphone",  "Headphone Jack";
    simple-audio-card,routing =
        "MIC_IN", "Mic Jack",
        "Headphone Jack", "HPOL",
        "Headphone Jack", "HPOR";
    simple-audio-card,hp-det-gpio = <&gpio2 RK_PC6 GPIO_ACTIVE_LOW>; /* GPIO86 */
    simple-audio-card,codec-hp-det = <1>;
};
```

Topologi DAPM terlihat di debugfs:
`Mic Jack`, `Headphone Jack`, `HiFi Capture/Playback`, `Voice Capture/Playback` — artinya card terbentuk dengan benar.

### 8.2 Temuan — routing benar-benar gagal **[terverifikasi dari dmesg]**

```
asoc-simple-card rk817-sound: rk817-hifi <-> ff070000.i2s mapping ok
asoc-simple-card rk817-sound: ASoC: no sink widget found for MIC_IN
asoc-simple-card rk817-sound: ASoC: Failed to add route Mic Jack -> direct -> MIC_IN
asoc-simple-card rk817-sound: ASoC: no source widget found for HPOL
asoc-simple-card rk817-sound: ASoC: Failed to add route HPOL -> direct -> Headphone Jack
asoc-simple-card rk817-sound: ASoC: no source widget found for HPOR
asoc-simple-card rk817-sound: ASoC: Failed to add route HPOR -> direct -> Headphone Jack
```

1. **Codec RK817 vendor tidak punya DAPM widget analog.** `debugfs/asoc/.../codec:rk817-codec/dapm/` hanya berisi `HiFi Capture/Playback`, `Voice Capture/Playback`, dan `bias_level` — tidak ada `MIC_IN`, `HPOL`, `HPOR`, `SPKO`. Karena itu **semua** baris routing gagal. Mengganti nama ke `"MIC"`/`"Headphones"` (resep mainline) **tetap akan gagal** di driver vendor ini.
2. **Yang benar untuk kernel ini: hapus `simple-audio-card,routing`.** Codec mengatur jalur lewat kcontrol kustom, bukan DAPM. Card tetap terbentuk dan playback tetap jalan.
   ```dts
   rk817-sound {
       compatible = "simple-audio-card";
       simple-audio-card,format = "i2s";
       simple-audio-card,name = "rockchip,rk817-codec";
       simple-audio-card,mclk-fs = <256>;
       simple-audio-card,widgets =
           "Microphone", "Mic Jack",
           "Headphone",  "Headphone Jack";
       simple-audio-card,hp-det-gpio = <&gpio2 RK_PC6 GPIO_ACTIVE_LOW>;
       simple-audio-card,codec-hp-det = <1>;
       /* routing DIHAPUS */
   };
   ```
   Untuk porting ke mainline, baru gunakan routing upstream (`"MICL", "Mic Jack"`, `"Headphones", "HPOL"`, dst.) karena driver mainline memang punya widget tersebut.
3. **Kcontrol aktual** (`amixer -c 0`), **[terverifikasi]**:

   | Control | Nilai saat audit | Arti |
   |---|---|---|
   | `Playback Path` | `SPK_HP` (3) | speaker + headphone aktif bersamaan |
   | `Capture MIC Path` | `MIC OFF` (0) | **mikrofon dimatikan** |
   | `Playback Volume` | 107,107 / max 237 | |
   | `Record Volume` | 255,255 / max 255 | |
   | `Headphone Jack` | off | tidak ada headphone tercolok |

   Capture tidak akan bekerja sampai `Capture MIC Path` di-set ke `Main Mic`:
   ```bash
   amixer -c 0 sset 'Capture MIC Path' 'Main Mic'
   ```
   `Playback Path=SPK_HP` juga berarti speaker tidak otomatis mute saat headphone masuk; uji apakah driver mengubahnya lewat hp-det. Jika tidak, ini regresi UX.

4. **Amplifier eksternal** — dmesg menunjukkan lookup `hp-ctl` dan `spk-ctl` gagal karena properti tidak ada. **DTB aktif juga menghapus** `use-ext-amplifier` dan `spk-mute-delay-ms` yang ada di stok V30.

   - Di semua DTB R36S, **tidak ada** `spk-ctl-gpios`/`hp-ctl-gpios`.
   - Hanya varian **Y3506** yang punya `spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>` (= GPIO116).
   - Pada board ini GPIO116 **tidak diklaim** siapa pun dan pinconf-nya `output 0` — kandidat kuat enable amplifier, tetapi **belum terbukti** untuk V30.

   **Rekomendasi:**
   ```dts
   codec {
       compatible = "rockchip,rk817-codec";
       use-ext-amplifier;          /* kembalikan seperti stok V30 */
       spk-mute-delay-ms = <50>;
       hp-volume = <20>;
       spk-volume = <3>;
       /* hanya jika skematik/uji membuktikan enable amp di GPIO116: */
       /* spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>; */
   };
   ```
   Jangan menambah `spk-ctl-gpios` asal-asalan; salah pin bisa mematikan speaker atau menabrak fungsi lain.

5. **Pinctrl MCLK.** Codec memakai grup `i2s1-2ch-mclk` (bank2 RK_PC3 = GPIO83) dan I2S1 di `ff070000`. `mclk-fs=256` standar; tidak ada masalah clock yang terlihat.

---

## 9. USB / OTG / PHY

- `usb@ff300000` = OTG, `dr_mode = "otg"`, `phys = <&u2phy_otg>`.
- `usb@ff340000` (EHCI) + `usb@ff350000` (OHCI) = host (WiFi).
- PHY: `syscon@ff2c0000/usb2-phy@100` dengan `host-port` dan `otg-port`.
- `otg_switch` regulator + `extcon` charger tersedia → deteksi kabel/OTG berfungsi.

**Catatan DTB:** jika OTG tidak mendeteksi kabel, periksa `extcon = <&charger>` pada node charger dan `otg_switch` supply. Jangan mengubah `dr_mode` ke `host` tanpa memutus jalur VBUS.

---

## 10. OPP / DVFS / Thermal / PVTM / DMC

### 10.1 OPP CPU (aktif)

`408, 600, 816, 1008, 1200, 1248, 1296, 1416, 1512 MHz`

Perbedaan vs stok V30:
- Aktif **menambah** 408 MHz dan **menghapus** 1368/1440/1464/1488 MHz.
- Stok V30 punya tangga lebih rapat di atas.

Karena `vdd_arm` fixed 1350 mV dan DVS tidak ada, OPP tinggi tidak menaikkan tegangan. Patch kustom `darkosen-oc` juga membatasi policy:

```
cpufreq_dt: darkosen-oc: policy->max set to 1296000 kHz (dtb ceiling 1512000 kHz)
```

**[terverifikasi]** `scaling_max_freq = 1296000`, jadi 1416/1512 MHz ada di tabel tetapi **tidak pernah dipakai**. `thermal-cpufreq-0` cur_state = 0, jadi ini bukan throttling termal — murni keputusan patch OC. Jika ingin 1512, ubah patch/`avs` dan uji stabilitas.

### 10.2 OPP GPU

Tabel GPU aktif berisi 400/480/520 MHz; devfreq melaporkan:

```
available_frequencies = 400 480 520
cur_freq = 400
governor = simple_ondemand
```

Jadi GPU **tidak** memakai 528/666/786 (itu OPP DMC, bukan GPU). `mali` gagal membaca leakage dan jatuh ke `pvtm-volt-sel=1`, tetapi tetap berjalan di `vdd_logic` 1100 mV.

### 10.3 Thermal

| Zone | Trip | Aksi |
|---|---|---|
| `soc-thermal` | 70 °C, 85 °C, 115 °C (crit) | passive polling 20 ms |
| `gpu-thermal` | — | passive polling 100 ms |

Saat audit: `soc-thermal = 64,6 °C`, `gpu-thermal = 62,9 °C`, `thermal-cpufreq-0 cur_state=0` (tidak throttling), load average ~2,2. Thermal sehat.

### 10.4 PVTM — warning normal, bukan kerusakan **[terverifikasi]**

```
rockchip-pvtm ff010000.syscon:pmu-pvtm: failed to get rst 0 pmu
rockchip-pvtm ff148000.syscon:pvtm:      failed to get rst 0 core
cpu cpu0: leakage=8
mali ff400000.gpu: Failed to get leakage
rockchip-dmc dmc: Failed to get leakage
```

Penyebab sebenarnya:

- DTSI **vendor Rockchip sendiri** (`px30.dtsi`) mendefinisikan `pmu-pvtm`/`pvtm` hanya dengan `clocks`, **tanpa `resets`**. Jadi warning `failed to get rst` muncul di semua board PX30/RK3326, bukan bug DTB ini.
- OTP PX30 hanya menyediakan `cpu_leakage` dan `performance`; **tidak ada** `gpu_leakage`/`ddr_leakage`. Karena itu Mali & DMC gagal membaca leakage dan memakai fallback `pvtm-volt-sel=1`.
- CPU membaca `cpu_leakage` dari OTP → `leakage=8`, `pvtm=52369`, `bin-scale=13`.

**Jangan menambahkan `resets` asal-asalan**; ID reset PVTM tidak ada di binding PX30 dan bisa membuat probe gagal. Ini bukan prioritas perbaikan.

### 10.5 DMC / devfreq — bekerja, tetapi ada race DFI **[terverifikasi]**

```
rockchip-dmc dmc: unable to get devfreq-event device : dfi
rockchip-dmc dmc: avs=0
rockchip-dmc dmc: failed to get vop bandwidth to dmc rate
rockchip-dmc dmc: failed to get vop pn to msch rl
rockchip-dmc dmc: l=-2147483648 h=2147483647 hyst=0 ...
vdd_logic: could not add device link dmc err -17
```

Tetapi runtime membuktikan DMC **tidak mati**:

```
available_frequencies = 528000000 666000000 786000000
cur_freq = 528000000
governor = dmc_ondemand
trans_stat: 271 transisi 528→786, 271 transisi 786→528 (total 542)
```

- `ff610000.dfi` **sudah ter-bind** ke `rockchip-dfi` sekarang, tetapi DMC probe lebih dulu (2,944 s) sehingga `devfreq-event` tidak terpasang. Ini **race probe**, bukan driver hilang.
- `avs=0`, `l/h = INT_MIN/INT_MAX`, dan `vop bandwidth` gagal → governor tidak punya input beban display/DFI, tetapi masih memakai `system-status-freq` (mis. normal 528 MHz, performance 666 MHz) dan transisi tetap terjadi.
- `vdd_logic ... -17` = EEXIST (benign).

**Rekomendasi:**
- Solusi bersih: buat DMC menunggu DFI (deferred probe) atau rebind DMC setelah DFI siap:
  ```bash
  echo dmc > /sys/bus/platform/drivers/rockchip-dmc/unbind
  echo dmc > /sys/bus/platform/drivers/rockchip-dmc/bind
  ```
  (uji dulu di SD cadangan; rebind DMC mengubah timing DDR).
- Alternatif: tambahkan `rockchip,dfi = <&dfi>`/dependency di driver, atau naikkan prioritas probe DFI.
- Jangan menonaktifkan DMC; 528/666/786 sudah memberi scaling nyata.

---

## 11. Perbandingan DTB: Aktif vs Stok V30 vs Varian Lain

Terdapat **37 varian `rk3326-r36s-linux.dtb`** di `/boot/dtb/r36s` (belum termasuk `clone/`, `soysauce/`, dll). MD5 DTB aktif **tidak cocok dengan satu pun** berkas stok → DTB aktif adalah hasil kustomisasi.

| Aspek | DTB aktif | Stok V30 (`R36S-V30 2025-18-11 2603`) | `rg351mp-kernel` (V22 2545) |
|---|---|---|---|
| model | Game Console R36S V30 (2025-11-18, PCB lot 2603) | R36S-V30 2025-11-18 2603 | R36S for linux based on Rockchip rk3326 |
| compatible | + `gameconsole,r36s-v30` | hanya rk3326 | — |
| panel compatible | `elida,kd35t133`, `simple-panel-dsi` | `simple-panel-dsi` | `elida,kd35t133` |
| clock | 58 MHz | 29 MHz | 58 MHz |
| refresh | 78,2 Hz | 59,94 Hz | 78,21 Hz |
| init seq | b574da72 | b574da72 | b574da72 |
| battery | `rk817,battery` | `rk817,battery`,`rk817_fg` | `rk817,battery` (?) |
| LED | heartbeat GPIO17 | bicolor GPIO77 | bicolor GPIO77 |
| tombol | `gpio-keys` | `odroidgo3-keys` | `gpio-keys` |
| charge-animation | tidak ada | ada | ya |
| codec | tanpa amp ext | `use-ext-amplifier` | ? |

**Kesimpulan:** DTB aktif adalah **hibrida**: relabel V30 + timing panel rg351mp (78 Hz) + skema LED/tombol gaya varian lain + regresi audio (amp ext hilang). Ini menjelaskan hampir semua anomali.

### 11.1 Matriks varian penting

| Varian | Panel | clk | Refresh | Init hash | Kapasitas | Catatan |
|---|---|---|---|---|---|---|
| V30 2603 (stok) | simple-panel-dsi | 29 M | 59,94 | b574da72 | 3380 | baseline benar |
| V22 2545 rg351mp | elida,kd35t133 | 58 M | 78,21 | b574da72 | 3380 | timing overclock |
| V22 2545 r36s | elida,kd35t133 | 29 M | 59,94 | b574da72 | 3380 | 60 Hz |
| V21 2602/2604 | elida,kd35t133 | 29 M | 59,94 | b574da72 | 3380 | 60 Hz |
| V12 Panel 4 | elida,kd35t133 | 29 M | 59,94 | 3a5cae38 | 3380 | init beda |
| V12 Panel 0 | elida,kd35t133 | 29 M | 59,94 | e854613f | 3140 | init beda |
| R36S-Y02 | elida,kd35t133 | 29 M | 59,94 | 2878d121 | 3140 | init beda |
| R36S-Plus V20 | elida,kd35t133 | 36,5 M | 59,87 | c9b10dd9 | 3140 | 720×720 |
| HL-R50H V11 | elida,kd35t133 | 64 M | 60,05 | — | 3380 | 720×1280 |

Semua varian 640×480 yang sehat memakai **29 MHz / 59,94 Hz**. Yang 78 Hz hanya turunan `rg351mp-kernel`. **Gunakan 29 MHz sebagai default aman.**

---

## 12. Rekomendasi Desain / Perbaikan DTB

### 12.1 Prioritas P0 (fungsional / risiko hardware)

1. **Kembalikan timing panel ke 60 Hz** (29 MHz) kecuali ada bukti panel V30 memang 78 Hz. Ini juga mengembalikan mode DRM dari `640x480p78` ke `640x480p60`.
2. **Perbaiki compatible panel** — jangan pakai `elida,kd35t133` untuk panel NV3051D 640×480.
3. **Hapus `heartbeat` di GPIO17**; LED fisik ada di GPIO77 dan sudah dikelola userspace ArkOS.
4. **Audio** — hapus `simple-audio-card,routing` (semua route gagal), kembalikan `use-ext-amplifier` + `spk-mute-delay-ms`, dan set `Capture MIC Path` ke `Main Mic` bila mikrofon dipakai.
5. **Hapus/benahi `bat_low_gpio` yang menunjuk GPIO77** agar tidak bersaing dengan LED userspace.

### 12.2 Prioritas P1 (stabilitas)

6. **DMC/DFI** — atasi race probe (deferred probe/rebind), jangan menonaktifkan DMC.
7. **Baterai** — set `power_off_thresd` ≥3300 mV; pertimbangkan OCV curve stok V30 (mulai 3300 mV, bukan 3165 mV). `rk817_fg` tidak ada di kernel ini, jadi jangan diandalkan.
8. **SD/eMMC** — pertimbangkan mengembalikan `vcc_sd` ke 3.3 V dan `uboot_mode` LDO5 (3.3 V saat init) seperti stok V30.
9. **Card detect** — debounce GPIO110 tidak didukung (`missing set_debounce`); andalkan `card-detect-delay` atau pindahkan CD ke pin yang mendukung debounce.

### 12.3 Prioritas P2 (kualitas)

10. **Unit power_supply USB** — perbaiki driver (4200 → 4200000) atau normalisasi di userspace.
11. **`enable-gpios` panel** — jangan tambahkan tanpa skematik; mainline juga tidak memakainya.
12. **OPP/CPU cap** — dokumentasikan bahwa policy max 1296 MHz dari patch `darkosen-oc`, bukan dari DT.
13. **Joypad deadzone** — aktif 64 vs stok 384; naikkan bila stick drift.
14. **GPIO69 & GPIO509–511** — audit apakah benar-benar tak terpakai.

### 12.4 Contoh fragmen DTB gabungan (referensi)

```dts
/* 1. Panel 60 Hz + compatible jujur (NV3051D) */
&dsi {
    panel@0 {
        compatible = "simple-panel-dsi";        /* atau rocknix,generic-dsi */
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

/* 2. LED: biarkan userspace mengelola GPIO77; jangan pasang heartbeat di GPIO17 */
/delete-node/ &heartbeat;   /* jika node heartbeat ada di DTB sumber */

/* 3. Audio: routing dihapus, amplifier dikembalikan seperti stok V30 */
&rk817_sound {
    /delete-property/ simple-audio-card,routing;
};

&rk817_codec {
    use-ext-amplifier;
    spk-mute-delay-ms = <50>;
    hp-volume = <20>;
    spk-volume = <3>;
    /* spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>; hanya jika terverifikasi */
};

/* 4. Baterai aman: jangan andalkan rk817_fg (tidak ada di kernel ini) */
&battery {
    power_off_thresd = <3300>;
};
```

> Nomor pin dan nama node **wajib** dicocokkan dengan skematik board sebelum dipakai. Fragmen ini adalah referensi, bukan patch siap-tempel.

---

## 13. Checklist Validasi (perintah)

```bash
# 1. Pastikan DTB yang dipakai
cat /proc/device-tree/model; echo
cat /proc/device-tree/compatible | tr '\0' '\n'

# 2. Cek probe & deferred
dmesg | grep -iE 'deferred|probe|failed|error|517'

# 3. Panel / DSI
dmesg | grep -iE 'dsi|panel|vop|drm'
cat /sys/kernel/debug/dri/*/state 2>/dev/null | head

# 4. GPIO & pinctrl
cat /sys/kernel/debug/gpio
cat /sys/kernel/debug/pinctrl/*/pinmux-pins
cat /sys/kernel/debug/pinctrl/*/pinconf-pins

# 5. Regulator
cat /sys/kernel/debug/regulator/regulator_summary

# 6. Baterai / charger
for p in /sys/class/power_supply/*; do echo "== $p"; cat $p/uevent; done

# 7. Audio
aplay -l; arecord -l
cat /sys/kernel/debug/asoc/*/dapm/Mic\ Jack
amixer -c 0 contents | head -50

# 8. PVTM / DMC
dmesg | grep -iE 'pvtm|leakage|dmc|dfi|devfreq'

# 9. Termal
cat /sys/class/thermal/thermal_zone*/temp
cat /sys/class/thermal/thermal_zone*/type

# 10. Bandingkan DTB
for f in /boot/dtb/r36s/*/rk3326-r36s-linux.dtb; do
  echo -n "$(md5sum "$f" | cut -d' ' -f1)  ";
  fdtget -t s "$f" / model;
done
```

---

## 14. Rencana Aksi Berprioritas

| # | Aksi | Dampak | Risiko jika dibiarkan |
|---|---|---|---|
| P0-1 | Kembalikan panel ke 29 MHz / 60 Hz | Stabilitas & daya | Tearing, panel cepat panas/rusak |
| P0-2 | Perbaiki compatible panel | Portabilitas | Salah driver di mainline/U-Boot |
| P0-3 | Hapus heartbeat GPIO17; LED tetap di GPIO77 | LED benar | LED tidak konsisten / pin salah |
| P0-4 | Hapus routing audio + restore `use-ext-amplifier` | Audio benar | Warning ASoC, mic mati, pops |
| P0-5 | Set `power_off_thresd` 3300 mV + OCV stok V30 | Baterai aman | Mati mendadak di “0%” |
| P1-1 | Benahi DFI/DMC ordering | DRAM scaling | Boros daya / throttling gagal |
| P1-2 | Kembalikan `vcc_sd` 3.3 V + `uboot_mode` LDO5 | Kompatibilitas SD | Kartu 3.3 V gagal init |
| P1-3 | Verifikasi GPIO17/GPIO116 dengan skematik | Hindari pin salah | Konflik pin / amp mati |
| P2-1 | Perbaiki unit USB psy | Logika charging | Daemon salah baca |
| P2-2 | Debounce card detect | Stabilitas SD | Kartu terdeteksi putus-putus |
| P2-3 | Naikkan joypad deadzone (64 → ~384) | Stick tidak drift | Input melayang |
| P2-4 | Audit GPIO69/509–511 | Kebersihan DT | Pin menggantung |

---

## 15. Referensi

- `https://github.com/icefirex/nixos-r36s` — DTS mainline R36S (mux joystick, NV3051D, bukan ST7701).
- `https://github.com/immo2n/R36S-K36-DTB-PATCH` — patch DTB varian R36S.
- `https://github.com/lcdyk0517/arkos4clone/issues/530` — diskusi varian panel/clone.
- `https://rocknix.org/devices/unbranded/game-console-r35s-r36s` — catatan hardware.
- `https://handhelds.miraheze.org/wiki/R36S_Overview` — spesifikasi umum.
- `https://github.com/southoz/dArkOSRE-R36/wiki/DTB-Elements` — elemen DTB RK817 (bat_low, dc_det).
- `https://gist.github.com/macromorgan/28a253782fcd157db84e09942f9b6cf7` — patch audio RK817 upstream (nama widget `MIC`, `HPOL`, `HPOR`).
- Kernel source: `arch/arm64/boot/dts/rockchip/rk3326-odroid-go2.dts` (referensi regulator/OPP/baterai).
- Panel: ROCKNIX `generic-dsi` / sequence **NV3051D “ArkOS Panel 4”**; bandingkan dengan `icefirex/nixos-r36s` (`panel_description`, 29 MHz, 640×480).
- Vendor DTSI: `rockchip-linux/kernel` branch `develop-4.4`, `arch/arm64/boot/dts/rockchip/px30.dtsi` (pvtm tanpa resets, OTP hanya `cpu_leakage`).

---

## 16. Pendalaman Lanjutan (Deep Dive)

Bagian ini berisi hasil penelusuran tahap kedua: pembuktian runtime, pembacaan driver/service userspace, dan koreksi atas beberapa kesimpulan awal.

### 16.1 Panel & DSI — bukti runtime

`debugfs/dri/0/summary` **[terverifikasi]**:

```
VOP [ff460000.vop]: ACTIVE
  Connector: DSI
  Display mode: 640x480p78
  clk[58000] real_clk[58000] type[8] flag[8000000a]
  H: 640 940 1140 1440
  V: 480 497 502 515
```

- `real_clk = 58.000 kHz` (58 MHz), bukan 29 MHz.
- H: aktif 640, lalu front 300, sync 200, back 300 → total 1440.
- V: aktif 480, lalu front 17, sync 5, back 13 → total 515.
- Refresh = 58.000.000 / (1440 × 515) = **78,21 Hz**.
- Nama mode DRM sendiri adalah `640x480p78`, jadi ini bukan estimasi.

`clk_summary` juga menunjukkan `dclk_vopb = 58.000.000`, konsisten.

**Init sequence** (763 byte, 153 perintah DCS) memiliki format Rockchip `[type delay len data…]`:

| Posisi | Entry | Arti |
|---|---|---|
| awal | `15 00 02 ff 30` | DCS short write: `0xFF 0x30` (BK0) |
| awal | `15 00 02 ff 52`, `… ff 01` | pilih bank NV3051D |
| tengah | `15 00 02 e3 00`, `25 10`, `28 6f`, `29 01`, `2a df` | power/panel setting |
| akhir | `15 00 02 36 02` | address set |
| akhir | `05 c8 01 11` | sleep out, delay **200 ms** |
| akhir | `05 14 01 29` | display on, delay **20 ms** |

Pola `FF 30 / FF 52 / FF 01` + BK2/BK3 ini identik dengan **NV3051D “ArkOS Panel 4”** yang dipakai DTS mainline R36S, bukan ST7701.

**Konsekuensi overclock 78 Hz:**

- Panel NV3051D R36S dispesifikasikan 60 Hz; semua DTB 640×480 yang sehat (V30 stok, V21, V22 r36s) memakai 29 MHz / 59,94 Hz.
- 78 Hz menaikkan pixel clock 2× (29→58 MHz) dan bitrate DSI 174→348 Mbps/lane.
- Gejala yang mungkin: tearing, flicker halus, panel tertentu gagal init saat cold boot, konsumsi daya panel naik.
- Mengembalikan timing 29 MHz juga membuat mode DRM menjadi `640x480p60`.

> **Catatan:** kernel vendor hanya memiliki compatible `simple-panel-dsi` (hasil `strings /boot/Image`), jadi `elida,kd35t133` tidak pernah match di sini. Namun tetap harus diperbaiki agar DTB tidak menyesatkan saat diporting.

### 16.2 LED, GPIO17, dan service ArkOS

Bukti dari userspace **[terverifikasi]**:

| Berkas | Isi | Arti |
|---|---|---|
| `/usr/local/bin/Change LED to Red.sh` | `echo 77 > export; echo 1 > gpio77/value` | LED = GPIO77, 1 = merah |
| `/usr/local/bin/Change LED to Green.sh` | `echo 77 > export; echo 0 > gpio77/value` | 0 = hijau |
| `/usr/local/bin/batt_life_warning.py` | baca/tulis `gpio77/value` | peringatan baterai |
| `/usr/local/bin/fix_power_led` | `echo 77 > export; echo 1 > value` | set merah saat boot |
| `/etc/systemd/system/fix-power-led.service` | `ExecStart=fix_power_led` | dipanggil saat boot |
| `/etc/systemd/system/351mp.service` | `ExecStart=fix_power_led` (juga) | **dipanggil dua kali** |

Karena dua service mengekspor GPIO77, muncul:

```
gpio-77 (sysfs): gpiod_request: status -16
```

Ini **benign**: `fix_power_led` memakai `2>/dev/null || true`. Jadi `EBUSY` bukan konflik kernel, hanya double-export userspace.

**GPIO17:** hanya dipakai node `heartbeat` di DTB aktif. Stok V30 tidak mengonfigurasinya. Di DTB varian lain, GPIO17 dipakai sebagai `bat_low_gpio` (R36S-V12 Variant 2, G80C-MB) atau heartbeat di U-Boot G80C. Karena LED fisik terbukti di GPIO77, heartbeat di GPIO17 hampir pasti tidak mengontrol LED apa pun.

**Verifikasi yang disarankan (tanpa membongkar unit):**

```bash
# lihat LED saat GPIO77 diubah
echo 77 > /sys/class/gpio/export 2>/dev/null
echo out > /sys/class/gpio/gpio77/direction
echo 0 > /sys/class/gpio/gpio77/value   # hijau
echo 1 > /sys/class/gpio/gpio77/value   # merah
```

Jika LED bereaksi terhadap GPIO77 (dan tidak terhadap GPIO17), hapus node heartbeat GPIO17 dari DTB.

### 16.3 Audio — hasil diagnosis lengkap

**Routing gagal, bukan sekadar salah nama.** dmesg:

```
ASoC: no sink widget found for MIC_IN
ASoC: Failed to add route Mic Jack -> direct -> MIC_IN
ASoC: no source widget found for HPOL
ASoC: Failed to add route HPOL -> direct -> Headphone Jack
ASoC: no source widget found for HPOR
ASoC: Failed to add route HPOR -> direct -> Headphone Jack
```

`debugfs/asoc/.../codec:rk817-codec/dapm/` hanya berisi `HiFi Capture/Playback`, `Voice Capture/Playback`, `bias_level`. Tidak ada widget analog. Jadi:

- **Hapus `simple-audio-card,routing`** untuk kernel vendor ini.
- Mengganti ke `"MIC"`/`"Headphones"` hanya benar untuk driver mainline, bukan driver vendor 4.4 ini.

**Kontrol mixer aktual:**

```
Playback Path     = SPK_HP (3)     # speaker + headphone
Capture MIC Path  = MIC OFF (0)    # mikrofon mati
Playback Volume   = 107,107 / 237
Record Volume     = 255,255 / 255
Headphone Jack    = off
```

Implikasi:

- Capture tidak jalan sampai `Capture MIC Path` di-set `Main Mic`.
- `SPK_HP` berarti speaker tidak otomatis mute saat headphone masuk; perlu diuji apakah hp-det mengubah path.
- `hp-det-gpio` = GPIO86 active-low; `codec-hp-det = 1`.

**Amplifier:**

- DTB aktif menghapus `use-ext-amplifier` dan `spk-mute-delay-ms` (ada di stok V30).
- Semua DTB R36S tidak punya `spk-ctl-gpios`.
- Hanya Y3506 yang punya `spk-ctl-gpios = <&gpio3 RK_PC4 GPIO_ACTIVE_HIGH>` (GPIO116).
- Pada board ini GPIO116 **unclaimed** dan pinconf `output 0` → kandidat enable amp, tetapi belum terbukti.

**Rekomendasi minimal (tanpa skematik):**

```dts
&rk817_sound {
    /delete-property/ simple-audio-card,routing;
};
&rk817_codec {
    use-ext-amplifier;
    spk-mute-delay-ms = <50>;
};
```

### 16.4 RK817 — power, baterai, dan unit

**`vcc_ddr` 500 mV bukan kerusakan.** dmesg:

```
rk808 0-0020: support dcdc3 fb mode:-22, 943522816
vcc_ddr: at 500 mV
```

DCDC3 berjalan dalam **feedback mode** (tegangan diatur pembagi eksternal), sehingga register/sysfs tidak mencerminkan tegangan sebenarnya. `regulator-min/max` juga 0. Sistem berjalan stabil, jadi jangan mengubah apa pun berdasarkan angka ini; ukur di titik uji DDR bila perlu.

**DVS tidak ada:**

```
rk808-regulator: there is no dvs0 gpio
rk808-regulator: there is no dvs1 gpio
```

`vdd_arm` 950–1350 mV, efektif 1350 mV pada OPP tinggi. Tidak ada kendali DVS hardware.

**Baterai saat audit:**

| Properti | Nilai |
|---|---|
| status | Discharging |
| voltage_now | 3.582.000 µV |
| current_now | −673.000 µA |
| capacity | 46 % |
| charge_counter | **0** |
| charge_full | 3.380.000 µAh |
| health | Good |

`charge_counter=0` bukan karena compatible: `strings /boot/Image` **tidak memuat** driver `rk817_fg` sama sekali. Jadi string `"rk817_fg"` di stok V30 adalah **inert**. Yang menentukan adalah driver `rk817-battery`, yang memang mengekspos properti minimal.

Warning properti hilang:

```
rk817-battery: fb_temperature missing!
rk817-battery: energy_mode missing!
rk817-battery: zero_reserve_dsoc missing!
rk817-charger: power_dc2otg missing!
rk817-charger: otg5v_suspend_enable missing!
```

Properti ini **tidak ada di semua DTB R36S** yang diperiksa, jadi ini bukan regresi DTB aktif. Menambahkannya butuh nilai dari datasheet/desain baterai, bukan asal salin.

**Perbedaan yang benar-benar penting:**

- `power_off_thresd`: aktif **3000 mV**, stok V30 **3300 mV**.
- OCV awal: aktif **3165 mV**, stok V30 **3300 mV**.
- Dengan cutoff 3000 mV tetapi kurva 0% di 3165 mV, perangkat bisa berjalan “0%” selama beberapa menit lalu mati mendadak. Setidaknya samakan dengan stok V30.

**Bug unit USB power_supply [terverifikasi]:**

```
usb: VOLTAGE_MAX=4200    CURRENT_MAX=2000
ac : VOLTAGE_MAX=4200000 CURRENT_MAX=2000000
```

`usb` memakai mV/mA, `ac` memakai µV/µA → selisih 1000×. Ini bug driver, bukan DT; normalisasi di userspace bila ada daemon yang membacanya.

### 16.5 CPU / GPU / DMC / PVTM — angka runtime

**CPU dibatasi 1296 MHz oleh patch OC:**

```
darkosen-oc: cpufreq 1512, max_cpufreq_khz 1512000, opp_bin_sel 4
cpu cpu0: bin-scale=13
cpu cpu0: darkosen-oc: bin-scale override=4
cpu cpu0: darkosen-oc: avs_scale override, was 4, maxfreq 1512000
cpufreq_dt: darkosen-oc: policy->max set to 1296000 kHz (dtb ceiling 1512000 kHz)
```

`scaling_max_freq = 1296000`; `scaling_available_frequencies` masih mencantumkan 1512, tetapi tidak pernah dipakai. `thermal-cpufreq-0 cur_state=0`, jadi bukan throttling. Ini keputusan patch, bukan DT.

**GPU:**

```
available_frequencies = 400 480 520 MHz
cur_freq = 400 MHz
governor = simple_ondemand
```

Tabel GPU memang hanya 400/480/520; 528/666/786 adalah OPP DMC.

**DMC:**

```
available_frequencies = 528 666 786 MHz
cur_freq = 528 MHz
governor = dmc_ondemand
trans_stat: 271 × 528→786, 271 × 786→528
```

DMC **bekerja**. `dfi` sudah bound sekarang (`/sys/bus/platform/drivers/rockchip-dfi/ff610000.dfi`), tetapi DMC probe lebih dulu, sehingga `devfreq-event` tidak terpasang. Ini race probe, bukan driver hilang.

**PVTM:**

- Vendor `px30.dtsi` sendiri tidak mendefinisikan `resets` untuk `pmu-pvtm`/`pvtm`.
- OTP hanya punya `cpu_leakage` dan `performance`; tidak ada `gpu_leakage`/`ddr_leakage`.
- `failed to get rst` dan `Failed to get leakage` adalah **jalur normal** untuk SoC ini; CPU tetap mendapat `leakage=8`, `pvtm=52369`, `bin-scale=13`.

**Thermal:**

```
soc-thermal = 64,6 °C  (trip 70/85/115 °C)
gpu-thermal = 62,9 °C
thermal-cpufreq-0 cur_state = 0
```

Tidak ada throttling saat audit.

### 16.6 Storage, SD, dan RTC

`mmc0` (SD card root) **[terverifikasi]**:

```
clock: 150000000 Hz
bus width: 4 bits
timing spec: sd uhs SDR104
signal voltage: 1.80 V
```

- `vqmmc` = `vccio_sd` (LDO5), di DT **fixed 1.8 V**.
- `vmmc` = `vcc_sd` (LDO6), aktif **3.0 V**; stok V30 memakai **3.3 V**.
- Stok V30 punya `uboot_mode` + `regulator-uboot-min/max-microvolt` pada LDO5 (1.8–3.3 V) agar U-Boot bisa init kartu di 3.3 V lalu kernel turun ke 1.8 V. **DTB aktif menghapus properti ini.**

Risiko: kartu yang butuh inisialisasi 3.3 V bisa gagal atau tidak stabil. Kartu `SB64G` saat ini berhasil di SDR104, tetapi kompatibilitas kartu lain bisa berbeda.

**Tidak ada eMMC / SPI NOR:**

- `dwmmc@ff390000` (eMMC) `disabled` — memang tidak ada eMMC.
- `rksfc` driver ada, tetapi `/proc/mtd` kosong → tidak ada SPI flash.
- RTC: `rk808-rtc`, `/dev/rtc0`, `since_epoch` valid.

### 16.7 USB / WiFi

- Driver built-in: `rtl8188fu`; module out-of-tree: `8188eu`.
- USB ID `0bda:0179`, `wlan0` **UP** dan terhubung ke SSID `@ikatan.kasih`.
- MAC `0c:c6:55:44:57:43` (fallback efuse; `get_wifi_addr_vendor` gagal, tetapi MAC tetap terisi).
- `rfkill` phy0/phy1 tidak terblokir.
- `rockchip_wifi_power: rfkill-wlan driver has not Successful initialized` → warning karena board memakai WiFi USB, bukan SDIO/RF-kill Rockchip. Tidak mengganggu.

### 16.8 Pinctrl & kepemilikan GPIO — angka final

- Total pin: 128.
- GPIO yang punya owner di `debugfs/gpio`: **29**.
- Pin yang diminta driver tetapi mux-nya “UNCLAIMED”: **9** — ini normal untuk GPIO yang tidak punya state pinctrl (`cd`, `reset-gpios`, `amux-*`, hp-det).
- Pin yang mux ke grup pinctrl tetapi tidak diminta konsumen: **GPIO69** (`gpio2 RK_PA5`, grup `btn-pins`). Tidak berbahaya, hanya pin ekstra.
- **GPIO110** (`cd` untuk `ff380000`/SDIO):
  - pinconf: pull-down, input high.
  - dmesg: `gpiod_set_debounce: missing set() or set_debounce() operations`.
  - Artinya debounce hardware tidak tersedia di bank GPIO3; andalkan `card-detect-delay` (aktif 800 ms) atau pindahkan CD.
- **GPIO3** (`cd` untuk SD utama): pull-up, input low saat kartu terpasang — benar.
- **GPIO116** (`gpio3 RK_PC4`): unclaimed, output 0; kandidat speaker enable (lihat 16.3).

### 16.9 Perintah verifikasi tambahan

```bash
# Panel / mode aktif
sudo cat /sys/kernel/debug/dri/0/summary

# Init sequence & compatible panel
fdtget -t s /boot/rk3326-r36s-linux.dtb /dsi@ff450000/panel@0 compatible
fdtget /boot/rk3326-r36s-linux.dtb /dsi@ff450000/panel@0 panel-init-sequence | wc -c

# LED: pastikan GPIO77 yang bereaksi
cat /sys/class/leds/*/trigger
cat /sys/kernel/debug/gpio | grep -E 'gpio-(17|77)'

# Audio: routing & mixer
dmesg | grep -i 'Failed to add route'
amixer -c 0 contents
amixer -c 0 cget numid=1
amixer -c 0 cget numid=2

# CPU cap
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq
dmesg | grep darkosen-oc

# DMC / DFI
cat /sys/class/devfreq/dmc/trans_stat
readlink /sys/bus/platform/drivers/rockchip-dfi/ff610000.dfi

# SD
sudo cat /sys/kernel/debug/mmc0/ios
grep -E 'vccio_sd|vcc_sd' /sys/kernel/debug/regulator/regulator_summary

# WiFi
cat /sys/class/net/wlan0/address
iw dev wlan0 link
```

### 16.10 Ringkasan koreksi terhadap laporan awal

| Klaim awal | Koreksi setelah pendalaman |
|---|---|
| Panel “ST7701-style” | **NV3051D/NV3052** (ArkOS Panel 4), 153 perintah DCS |
| “GPIO77 konflik kernel” | LED memang di GPIO77; `EBUSY` hanya double-export dua service ArkOS |
| “PVTM rusak, tambah resets” | Warning normal; DTSI vendor sendiri tidak punya resets; jangan tambah asal |
| “DMC tidak sehat” | DMC bekerja 528/666/786; masalahnya race probe DFI + VOP bandwidth |
| “Kembalikan `rk817_fg`” | Driver `rk817_fg` tidak ada di kernel; string itu inert |
| “Routing audio ganti ke MIC/Headphones” | Driver vendor tidak punya widget itu; **hapus routing** |
| “`vcc_ddr` 500 mV curiga” | Artefak DCDC3 feedback mode; bukan indikasi kerusakan |
| “CPU bisa 1512” | Policy max 1296 MHz dari patch `darkosen-oc` |

---

### Lampiran A — Perbedaan kunci DTB aktif vs stok V30

| Properti | Aktif | Stok V30 |
|---|---|---|
| `model` | Game Console R36S V30 (2025-11-18, PCB lot 2603) | R36S-V30 2025-11-18 2603 |
| `compatible` root | + `gameconsole,r36s-v30` | tanpa |
| panel `compatible` | `elida,kd35t133`,`simple-panel-dsi` | `simple-panel-dsi` |
| panel clock | 58 MHz (78,2 Hz) | 29 MHz (59,94 Hz) |
| `reset-gpios` | gpio3 RK_PC0 (112) | gpio3 RK_PC0 (112) |
| battery compatible | `rk817,battery` | `rk817,battery`,`rk817_fg` (string kedua **inert**, driver tidak ada di kernel) |
| `power_off_thresd` | 3000 mV | 3300 mV |
| OCV awal | 3165 mV | 3300 mV |
| codec `use-ext-amplifier` | **tidak ada** | ada |
| codec `spk-mute-delay-ms` | **tidak ada** | 50 ms |
| codec routing | ada (gagal total) | sama (gagal total) |
| LED | heartbeat GPIO17 (salah) | bicolor GPIO77 (benar) |
| Tombol | `gpio-keys` + joypad | `odroidgo3-keys` + joypad |
| `charge-animation` | tidak ada | ada |
| OPP CPU | 408,600,816,1008,1200,1248,1296,1416,1512 | +1368,1440,1464,1488, tanpa 408 |
| policy CPU max | 1296 MHz (patch OC) | — |
| joypad deadzone | 64 | 384 |
| SD `vcc_sd` | 3000 mV | 3300 mV |
| LDO5 `uboot_mode` | tidak ada | ada (1.8–3.3 V saat U-Boot) |

### Lampiran B — Peta GPIO penting (aktif)

| Fungsi | gpiochip | Pin | Nomor | Catatan |
|---|---|---|---|---|
| DSI reset | gpio3 | RK_PC0 | 112 | active-low |
| HP detect | gpio2 | RK_PC6 | 86 | active-low |
| Amux A | gpio3 | RK_PB3 | 107 | joypad |
| Amux B | gpio3 | RK_PB0 | 104 | joypad |
| Amux EN | gpio3 | RK_PB5 | 109 | joypad |
| DC detect | gpio0 | RK_PB3 | 11 | charger |
| Bat low (declared, inert) | gpio2 | RK_PB5 | 77 | driver tidak mem-parse |
| LED fisik | gpio2 | RK_PB5 | 77 | userspace ArkOS (1=merah, 0=hijau) |
| Heartbeat DTB (salah) | gpio0 | RK_PC1 | 17 | tidak ada LED / mungkin bat_low |
| Speaker amp (kandidat) | gpio3 | RK_PC4 | 116 | unclaimed, output 0; dipakai Y3506 |
| Vol up | gpio2 | RK_PA0 | 64 | gpio-keys |
| Vol down | gpio2 | RK_PA1 | 65 | gpio-keys |

> Nomor pin bank dihitung dengan basis bank (gpio0=0, gpio1=32, gpio2=64, gpio3=96) + nomor pin RK_Pxn.

---

*Laporan ini bersifat read-only dan siap dijadikan dasar penyusunan DTB baru. Semua perubahan DTB sebaiknya diuji di SD cadangan sebelum ditulis ke perangkat utama.*

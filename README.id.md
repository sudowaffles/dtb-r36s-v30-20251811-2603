# DTB R36S V30 Panel 4

**[English](README.md)** · **Bahasa Indonesia**

Device tree untuk **satu** tipe handheld saja:

**Game Console R36S V30 2025-11-18 Panel 4** (sablon PCB **2603**)

`2603` adalah stempel lot pabrik di motherboard, bukan property Device Tree. Paket ini diuji di unit itu. Papan lain bertuliskan 2603 tidak otomatis sama jika panel atau radio berbeda.

Sudah diuji di:

- [dArkOSen 08152026](https://github.com/djparentx/dArkOSen-R36S/releases/tag/08152026)
- [dArkOSen 08312026](https://github.com/djparentx/dArkOSen-R36S/releases/tag/08312026)

> **Ini bukan DTB untuk semua R36S.**
>
> Revisi lain (V12, V21, V22, Y02, HL-R36H, Panel 0, dan seterusnya) butuh file sendiri. Memasang DTB yang salah bisa membuat layar hitam.

## Unduh

Klik tautan di bawah. Jangan ganti nama file.

- [rk3326-r36s-linux.dtb](https://github.com/sudowaffles/r36s-v30-panel4-dtb/raw/main/dtb/rk3326-r36s-linux.dtb) (kernel)
- [rg351mp-uboot.dtb](https://github.com/sudowaffles/r36s-v30-panel4-dtb/raw/main/dtb/rg351mp-uboot.dtb) (U-Boot)

## Pasang

1. Colokkan kartu SD ke komputer. Buka partisi **BOOT**.
2. Cadangkan dulu `rk3326-r36s-linux.dtb` dan `rg351mp-uboot.dtb` yang ada (salin ke folder lain).
3. Salin kedua file unduhan ke BOOT. Namanya harus tetap:
   - `rk3326-r36s-linux.dtb`
   - `rg351mp-uboot.dtb`
4. Keluarkan kartu dengan aman, masukkan ke konsol, lalu nyalakan.

## Kembalikan (jika bermasalah)

Salin file cadangan Anda kembali ke BOOT, menimpa kedua file di atas.

## Tes perangkat

Semua butir di bawah lulus pada unit V30 2025-11-18 Panel 4 (PCB **2603**) dengan dArkOSen 08152026 dan 08312026.

| Tes | Status |
| --- | --- |
| Logo U-Boot dan boot kernel | Lulus ✅ |
| Panel 640×480, tidak flicker | Lulus ✅ |
| Backlight | Lulus ✅ |
| Reboot hangat 3 kali | Lulus ✅ |
| Speaker (terdengar di bawah 40%) | Lulus ✅ |
| Deteksi jack headphone | Lulus ✅ |
| Rocker volume | Lulus ✅ |
| Analog stick (tidak drift saat netral) | Lulus ✅ |
| Tombol wajah, D-pad, shoulder, Start/Select | Lulus ✅ |
| Wi-Fi scan dan konek | Lulus ✅ |
| Sleep dan bangun (layar, input, Wi-Fi) | Lulus ✅ |
| Slot SD kedua (SD2) | Lulus ✅ |
| USB / OTG storage | Lulus ✅ |
| Deteksi charge dan level baterai | Lulus ✅ |
| Beban 3D / PortMaster ~15 menit | Lulus ✅ |
| LED status | Lulus ✅ |
| Shutdown bersih | Lulus ✅ |

## Build ulang (opsional)

Jika Anda punya [`dtc`](https://git.kernel.org/pub/scm/utils/dtc/dtc.git) dan ingin compile dari sumber: `make`.

## Lisensi

GPL-2.0-only. Lihat [LICENSE](LICENSE).

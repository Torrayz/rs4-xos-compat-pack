<p align="center"><img src="docs/preview/banner.webp" alt="RS4 XOS Compatibility Pack" width="100%"></p>

<p align="center">
  <a href="https://github.com/Torrayz/rs4-xos-compat-pack/releases/latest"><b>Unduh</b></a> ·
  <a href="#persyaratan">Persyaratan</a> ·
  <a href="#pasang">Pasang</a> ·
  <a href="#kalau-hp-bermasalah">Penyelamatan</a> ·
  <a href="docs/PANDUAN.md">Panduan</a> ·
  <a href="docs/XARENA.md">Fitur XArena</a> ·
  <a href="docs/TEKNIS.md">Teknis</a> ·
  <a href="docs/MAINTENANCE.md">Peta perbaikan</a> ·
  <a href="CHANGELOG.md">Perubahan</a>
</p>

Modul KernelSU untuk **itel RS4 (`itel-S666LN`) dengan ROM port XOS 17**. Isinya mode performa yang mengikuti XArena
untuk **semua game**, overlay FPS, kunci panel notifikasi saat main, widget beranda, dan perbaikan fitur XOS yang rusak di
port ini: NFC, TranCharge 45 W, batas pengisian, bypass charging, dan voice changer. Semuanya diatur dari satu WebUI.

**Status:** v3.5 dalam pengujian, dengan bantuan offline, RS4 Doctor dan otomasi hemat daya. Untuk pemakaian harian,
gunakan [rilis stabil v3.3](https://github.com/Torrayz/rs4-xos-compat-pack/releases/latest). Hasil audit dan pengujian
lanjutan dicatat di [Issues](https://github.com/Torrayz/rs4-xos-compat-pack/issues).

> [!CAUTION]
> **DWYOR: Do With Your Own Risk.** Modul ini berjalan sebagai root. Kamu sendiri yang bertanggung jawab atas HP, data,
> dan akunmu. Cadangkan data dulu, baca [Persyaratan](#persyaratan), dan pastikan kamu tahu cara
> [mengembalikan HP](#kalau-hp-bermasalah) sebelum memasang. Tidak ada jaminan dalam bentuk apa pun.

> [!IMPORTANT]
> Paket ini **hanya** untuk satu model dan satu build ROM. Pemasang memeriksanya dan menolak perangkat lain, jadi jangan
> menghapus pemeriksaan itu. Edisi untuk ROM lain belum ada.

## Tampilan

<p align="center"><img src="docs/preview/overlay.webp" alt="Overlay di dalam game: versi mini, panel lengkap, dan pesan kunci panel" width="100%"></p>

<p align="center"><img src="docs/preview/halaman.webp" alt="Lima halaman overlay: FPS, Kondisi, Alat, Tampil, dan Mini" width="100%"></p>

<p align="center"><img src="docs/preview/widget.webp" alt="Widget beranda dalam beberapa ukuran dan palet warna" width="100%"></p>

| Beranda | Overlay dan kunci panel | Saran dari match |
| :---: | :---: | :---: |
| <img src="docs/preview/beranda.webp" alt="Beranda: baterai, suhu, beban, kontrol cepat" width="250"> | <img src="docs/preview/gaming.webp" alt="Gaming: overlay FPS dan kunci panel notifikasi" width="250"> | <img src="docs/preview/saran.webp" alt="Gaming: saran dan perbandingan sebelum sesudah" width="250"> |
| **Kontrol** | **Monitor** | **Tema** |
| <img src="docs/preview/kontrol.webp" alt="Kontrol: profil, layar, CPU harian" width="250"> | <img src="docs/preview/monitor.webp" alt="Monitor: grafik beban, suhu, daya, inti CPU" width="250"> | <img src="docs/preview/tema.webp" alt="Tema: 16 palet, mode, dan latar" width="250"> |

Angka di gambar adalah data contoh. Latar game dan wallpaper di gambar dibuat untuk dokumentasi ini.

## Yang didapat

| Fitur | Yang dilakukan |
| --- | --- |
| **Semua game** | Game apa pun yang terdaftar di XArena atau berkategori game langsung dikenali, termasuk yang baru dipasang. Mode Hemat, Seimbang, dan Performa mengikuti XArena |
| **Performa XOS untuk MLBB** | Pilihan khusus Mobile Legends untuk memakai aturan Performa bawaan XOS. Bawaannya mati. Perlu restart HP |
| **Overlay FPS** | Ketuk FPS untuk membaca grafik dan kondisi HP, mengatur respons sentuhan, atau memilih sampai empat info mini tanpa keluar game. [Lihat tombolnya](docs/PANDUAN.md#overlay) |
| **Kunci panel** | Usapan tak sengaja dari atas tidak membuka notifikasi. Darurat? Usap 2, 3, atau 4 kali beruntun |
| **Widget beranda** | Baterai, suhu, RAM, match terakhir, dan tombol cepat di beranda. Latarnya kaca buram dari wallpapermu, warnanya ikut palet. Bawaannya tidak terpasang |
| **Respons sentuhan** | Otomatis mengikuti XArena, atau pilih Ringan, Cepat, dan Maks untuk pemrosesan input saat main |
| **Log diagnostik** | Kejadian modul, WebUI, dan APK RS4 di Beranda. Saring masalah dan salin catatannya |
| **Anti salah sentuh** | Telapak di sisi layar diabaikan chip sentuh saat HP mendatar. Punya XArena tidak sampai ke chip di RS4. Bawaannya mati |
| **Saran match** | Membaca penyebab FPS turun, memberi satu langkah, lalu membandingkan hasil sebelum dan sesudahnya |
| **Resolusi game** | Per game, memakai fitur resmi Android. Layar HP dan aplikasi lain tidak ikut berubah |
| **[Renderer per game](docs/PANDUAN.md#renderer-per-game)** | Di aplikasi RS4 → Gaming: Bawaan, GLES Mali atau ANGLE (OpenGL ES lewat Vulkan). Berlaku setelah game dibuka ulang |
| **Jaringan** | Wi-Fi latensi rendah selama main, dan pilihan mengutamakan data seluler untuk game |
| **Bypass charging** | Sakelar XArena berfungsi di RS4: baterai berhenti diisi selama main |
| **Perbaikan XOS** | NFC, tiga mode TranCharge 45 W, batas pengisian, dan model suara GVoice |
| **Sistem** | Refresh rate, warna layar, animasi, DNS, ZRAM, governor, cache, dan menu daya dari WebUI |
| **Pengaman boot** | HP dua kali gagal menyala? Modul mematikan dirinya sendiri pada percobaan ketiga |

Semua yang diubah saat main dikembalikan begitu game ditutup, juga kalau proses modul mati di tengah jalan.

## Persyaratan

| | Yang dibutuhkan | Cek di Termux |
| --- | --- | --- |
| Perangkat | itel RS4 `itel-S666LN`, MediaTek MT6789 | `getprop ro.product.vendor.device` |
| ROM | Port XOS 17, Android 17, build `000470054` | `getprop ro.build.version.incremental` |
| Root | ReSukiSU atau KernelSU dengan dukungan WebUI. Diuji di ReSukiSU 4.2.0-rc3 | `su -c '/data/adb/ksud --version'` |
| SELinux | Enforcing | `su -c getenforce` |
| Modul lama | Modul terpisah NFC, TranCharge, bypass, dan sejenisnya harus dimatikan | Pemasang memberi tahu |
| Kernel | Bebas. Penghemat kernel hanya aktif di Aetherium 4.5 yang diuji, sisanya tetap jalan | `uname -r` |

Magisk dan APatch tidak didukung. Kalau satu saja berbeda, pemasang berhenti tanpa mengubah apa pun.

## Pasang

1. Cadangkan data penting, dan pastikan kamu bisa masuk ke Fastboot atau Recovery.
2. Unduh ZIP modul dari [halaman rilis](https://github.com/Torrayz/rs4-xos-compat-pack/releases/latest).
   Jangan memakai `Source code (zip)` dari GitHub, itu bukan modul.
3. Unduh `SHA256SUMS` dari rilis yang sama, simpan di sebelah ZIP, lalu jalankan:
   ```sh
   sha256sum -c SHA256SUMS
   ```
4. Buka ReSukiSU → **Modul** → **Pasang**, lalu pilih ZIP itu.
5. Restart, buka kunci HP, lalu tunggu sekitar satu menit.
6. Buka **RS4 XOS Compatibility Pack** → **WebUI**. Di Beranda, semua layanan harus bertanda hijau.

Memperbarui caranya sama. Setelan dan riwayat match tetap tersimpan.

## Kalau HP bermasalah

Tiga lapis, dari yang otomatis sampai manual. Langkah lengkap ada di [docs/PENYELAMATAN.md](docs/PENYELAMATAN.md).

1. **Otomatis.** Setiap kali HP menyala, modul mencatatnya dulu. Kalau dua kali berturut-turut Android tidak sampai
   menyala stabil, modul mematikan dirinya sendiri sebelum melakukan apa pun.
2. **Safe Mode KernelSU.** Tekan tombol volume bawah berkali-kali (lebih dari 3 kali) begitu logo muncul. Semua modul
   dilewati untuk boot itu, lalu matikan modul ini dari manager.
3. **Recovery atau ADB.** Buat berkas kosong bernama `disable`:
   ```sh
   touch /data/adb/modules/rs4_compat_pack/disable
   ```

Tidak ada partisi sistem yang ditulis. Tanpa modul ini, HP menyala seperti sebelum modul dipasang.

## Tanya jawab

<details><summary><b>Resolusinya bisa nyangkut setelah game ditutup?</b></summary>

Tidak. Yang dikecilkan hanya gambar game itu, lewat fitur resmi Android yang disimpan per aplikasi. Ukuran layar tidak
pernah diubah, dan Android sendiri menolak setelan ini untuk aplikasi yang bukan game. Ukuran layar saat ini tertulis di
bawah kartu Resolusi game. Mode Android terpilih dan skala tersimpan bisa berbeda. Saat dicopot, modul hanya
mencoba memulihkan skala yang masih sesuai dengan perubahan terverifikasi miliknya.
</details>

<details><summary><b>Game yang baru saya unduh perlu diatur dulu?</b></summary>

Tidak perlu. Begitu gamenya tampil, modul mengenalinya dari daftar XArena atau dari kategori yang ditulis pembuatnya, lalu
memakai mode XArena yang sedang dipilih. Game tanpa kategori cukup ditambahkan ke XArena sekali.
</details>

<details><summary><b>Apakah aman dari banned?</b></summary>

Modul tidak menyentuh proses, memori, atau berkas game. Overlay adalah gambar terpisah, dan datanya dibaca dari kernel.
Meski begitu, sebagian game melarang HP yang di-root, dan itu di luar kendali modul ini. Risiko akun ada padamu.
</details>

<details><summary><b>Kenapa HP lebih hangat di mode Performa?</b></summary>

Performa bisa meminta CPU bekerja di kecepatan tertinggi. Profil tambahan juga menaikkan target minimum chip,
ambang papan dan beberapa ambang peringatan suhu bodi Android. XOS tetap bisa membatasi layar lebih awal.
RS4 melepas dorongan CPU/GPU saat mendeteksi batas panas XOS atau kernel. Lihat rinciannya di **Gaming → Riwayat
match**. Untuk profil bawaan MediaTek, matikan **Longgarkan batas panas**.
</details>

<details><summary><b>Panel notifikasi tidak mau terbuka di dalam game?</b></summary>

Ketuk FPS → **Alat**. Lihat angka aktif di **Kunci panel**, lalu usap dari atas sebanyak itu (2, 3 atau 4 kali).
Kamu juga bisa mematikan kuncinya di sana.
</details>

<details><summary><b>Kenapa mode dan bypass tidak ada lagi di panel overlay?</b></summary>

Karena sudah ada di XArena, dan dua tombol untuk satu hal hanya membingungkan. Panel overlay sekarang hanya berisi yang tidak
dimiliki XArena. Fitur XArena mana yang benar-benar jalan di RS4 dirangkum di [docs/XARENA.md](docs/XARENA.md).
</details>

<details><summary><b>Widgetnya bikin berat atau boros?</b></summary>

Tidak saat main dan tidak saat layar mati: di dua keadaan itu ia berhenti total, tanpa pengecekan berkala. Ia baru bekerja saat
beranda tampil. Yang tidak memasangnya tidak mendapat proses tambahan apa pun. Angkanya ada di [Hasil uji](#hasil-uji).
</details>

<details><summary><b>Kenapa widget perlu aplikasi tambahan?</b></summary>

Karena Android hanya menerima widget dari aplikasi. Aplikasi RS4 berukuran sekitar 0,1 MB dan tidak memerlukan
izin tambahan. Modul menangani pekerjaan yang memerlukan root. Aplikasi ikut dicopot saat modul dihapus.
</details>

<details><summary><b>FPS pasti naik?</b></summary>

Tidak ada yang bisa menjanjikan itu. Kalau penyebabnya GPU penuh, resolusi game biasanya paling berpengaruh. Kartu
**Saran dari match terakhir** membandingkan match sebelum dan sesudah perubahan, dan mengatakan apa adanya kalau tidak ada
bedanya.
</details>

## Hasil uji

Semua diukur di satu HP, jadi angka di HP lain bisa berbeda. Cara ukurnya ada di [docs/TEKNIS.md](docs/TEKNIS.md).

| Yang diukur | Hasil |
| --- | --- |
| Boot, dari logo sampai siap | sekitar 155 detik → 41 detik |
| Biaya kernel per halaman RAM, inti besar | 2.957 → 2.043 ns (−31%) |
| Kunci panel terhadap panel XOS asli | satu dan dua usapan tertahan, tiga usapan membuka 5 dari 5 kali |
| Terkunci lagi setelah panel ditutup | 0,8 sampai 1,5 detik |
| Tambahan waktu boot dari pengaman boot | sekitar 0,06 detik |
| Overlay di layar virtual, ukuran 85% | Mini 0,70% satu inti, Alat 0,50%, RAM proses 57–59 MiB. [Cara ukur dan batas uji](docs/TEKNIS.md#tombol-saat-main) |
| Menutup WebUI di 11 momen berbeda | 66 kali tanpa crash manager. Di v3.2: 5 crash dari 24 |
| Widget di luar beranda | 0 ms CPU, dan 1–2 ms tiap ganti aplikasi |
| Widget selama beranda tampil | 0,3–0,9% satu inti kecil, RAM aplikasi 15–17 MB |
| Membaca ping | 1,4 ms CPU tiap 5 detik, cocok dengan `ss` |
| Memuat Beranda WebUI sampai lengkap | sekitar 0,65 detik, di v3.0 1,6 detik |
| Memuat halaman Gaming sampai lengkap | sekitar 0,65 detik, di v3.0 1,06 detik |
| Game baru dengan mesin tak dikenal, dari dibuka sampai dikenali | 1 sampai 3 detik |
| Satu match MLBB 6 menit di mode Performa | rata-rata 114 dari 120 FPS |

**Yang belum terbukti:**

- Pengaruh overlay dan resolusi terhadap FPS di dalam game belum diukur dengan perbandingan yang cukup.
- Android berhasil mengganti driver [di game uji RS4](docs/BUILD.md#uji-di-hp-sungguhan). Kompatibilitas dan manfaat FPS perlu diuji di tiap game.
- Game selain MLBB baru diuji dengan game buatan sendiri.
- Widget baru diuji di launcher bawaan XOS 17. Launcher lain seharusnya bisa, tetapi letak kacanya mungkin tidak pas.
- Anti salah sentuh: chip menerima perintahnya dan nilainya terbaca balik. Rasanya di tangan belum dinilai banyak orang.
- Pengaman boot diuji dengan boot tiruan dan `ksud` asli. Boot yang sungguh-sungguh gagal belum pernah terjadi.

Laporan dari HP lain sangat membantu.

## Mencopot

Hapus dari manager, lalu restart. Setelan, riwayat, profil panas, dan aplikasi widget ikut terhapus. RS4 mencoba
mengembalikan resolusi dan driver game yang masih cocok dengan catatan perubahan miliknya.
Kalau hanya mau berhenti sebentar, matikan modulnya lalu restart. Android tetap menyimpan pilihan per game.
Untuk kembali ke pengaturan standar, pilih resolusi **Asli** dan renderer **Bawaan** dulu.

## Membangun sendiri

```sh
git clone https://github.com/Torrayz/rs4-xos-compat-pack && cd rs4-xos-compat-pack
bash build.sh        # ZIP di out/
bash tests/run.sh    # uji tanpa mengubah HP
```

Sumber yang sama selalu menghasilkan ZIP yang sama. Overlay dan widget (Java), modul kernel (C), dan aplikasi uji punya
langkah sendiri di [docs/BUILD.md](docs/BUILD.md).

## Lisensi

[GPL-3.0](LICENSE), kecuali modul kernel di [`kernel/pageowner`](kernel/pageowner) yang GPL-2.0. Tidak ada berkas milik
itel, Transsion, MediaTek, atau pembuat game di repo ini. Semua merek milik pemiliknya masing-masing.

<details><summary><b>English</b></summary>

A KernelSU module for the **itel RS4 (`itel-S666LN`) running the XOS 17 port, build `000470054`** and nothing else. It
applies the XArena performance mode to every game, adds an FPS overlay with a notification-panel lock and an optional home
screen widget, explains why a match lost frames, and repairs NFC, TranCharge 45 W, the charge limit, bypass charging and the voice changer on this port.

**Do With Your Own Risk.** The installer refuses any other phone or ROM. If the phone fails to boot twice in a row, the
module disables itself. To disable it by hand, press volume-down repeatedly at the boot logo (KernelSU Safe Mode), or
create `/data/adb/modules/rs4_compat_pack/disable` from recovery. The WebUI and documentation are in Indonesian.
</details>

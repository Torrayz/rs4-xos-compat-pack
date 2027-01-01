# Fitur XArena di RS4

ROM ini berasal dari HP Transsion lain, jadi panel XArena menampilkan beberapa fitur yang perangkat kerasnya tidak ada di
RS4. Halaman ini merangkum mana yang jalan, mana yang jalan karena modul ini, dan mana yang hanya hiasan.

Isinya dibaca dari kode plugin XArena 17.0.0.244, lalu setiap tujuannya dicocokkan dengan layanan, driver, dan perangkat
keras di satu RS4 dengan layar FocalTech, Desember 2026. Yang ditandai "dicoba" pernah dijalankan langsung. Untuk bukti
per fitur, batas pengujian dan mode selain game, lihat [audit SmartPanel, Januari 2027](SMARTPANEL.md).

## Pembagian tugas

Supaya tidak ada dua tombol untuk satu hal, panel overlay hanya berisi yang tidak dimiliki XArena.

| Kebutuhan | XArena | Modul ini |
| --- | :---: | --- |
| Mode Hemat, Seimbang, Kinerja | ✓ | Menerapkannya. Di overlay hanya ditampilkan |
| Bypass charging | ✓ | Membuat sakelarnya berfungsi |
| Jangan ganggu | ✓ | Bisa otomatis tiap main, lewat WebUI |
| Bersihkan memori | ✓ | Sekali di awal main, hanya yang menganggur |
| Refresh rate, kecerahan, screenshot, rekam layar | ✓ | |
| FPS yang terus terlihat, grafik, rata-rata, terendah | | ✓ |
| Suhu, beban tiap inti, daya, sisa waktu main | | ✓ |
| Kunci panel notifikasi dan 2/3/4 usapan | | ✓ |
| Respons sentuhan saat Seimbang/Performa | Mengikuti mode | Alat atau WebUI → Gaming: Auto, Ringan, Cepat, Maks |
| Isi mini, ukuran, kepekatan, interval, peringatan, visibilitas overlay di rekaman | | ✓ |
| Wi-Fi latensi rendah, utamakan data game | | ✓ |
| Anti salah sentuh | tidak sampai ke chip | ✓ |

## Tab Kinerja

| Fitur | Di RS4 | Penjelasan |
| --- | --- | --- |
| Mode Hemat, Seimbang, Kinerja | Jalan karena modul, dicoba | XArena menyimpan pilihan dan mengirim satu pesan ke pengatur game Transsion. Yang mengubah CPU, batas panas, dan respons di RS4 adalah mesin gaming modul ini |
| Refresh rate, kecerahan, Wi-Fi | 120 Hz terukur; tombol lain perlu uji | Kecerahan dan Wi-Fi memakai fungsi sistem |
| Pembersihan Memori | Perintah ada | Lebih keras daripada milik modul: aplikasi yang sedang bekerja di latar bisa ikut ditutup |
| Kontrol → Pencegahan Salah Sentuh | **Tidak berpengaruh** | Areanya sampai ke driver layar, lalu dibuang karena driver FT8057S tidak mengenal perintahnya. Pakai **Anti salah sentuh** dari modul |
| Kontrol → Kontrol Kemiringan | Jalurnya lengkap, belum dicoba | Memakai giroskop |
| Jaringan → pilih jaringan, pindai, latensi | Jalur ada | Ping uji jaringan tidak sama dengan ping server game. Dual STA dan multilink v2 mati pada port ini |
| Kualitas Grafis → filter warna | Jalurnya lengkap | Perintahnya diterima oleh pengatur gambar MediaTek, dicoba tanpa mengubah warna. HDR dan resolusi super tidak ditawarkan di chip ini |

## Tab Alat

| Fitur | Di RS4 | Penjelasan |
| --- | --- | --- |
| Bypass charging | Jalan karena modul, dicoba | RS4 meneruskan sakelar ke driver. Untuk beban CPU saat bypass aktif, lihat [RS4 SmartPanel](#rs4-smartpanel) |
| Jangan Ganggu | Jalur ada | Periksa juga notifikasi dan pemulihan setelah keluar game |
| Suara Imersif | Jalurnya lengkap, belum dicoba | Diolah oleh pemutar suara Android, dan pustakanya ada |
| Efek LED belakang | Disaring Lite | XOS mengiklankan lampu model Note, tetapi jalur LED RGB gaming tidak ditemukan di RS4. Senter kamera berbeda |
| Main dengan layar mati, screenshot, rekam layar | Jalur ada, hasil perlu uji | Kunci game berbeda dari kunci layar biasa. Layanan tangkapan dan rekam layar tersedia |
| Kontroler Game | Belum dicoba | Butuh kontroler |
| Pilih & Cari | Belum dicoba | Butuh internet |
| Hitung Mundur Kebangkitan | Belum dicoba | |

## RS4 SmartPanel

Di port 000470054, pembaca suhu SmartPanel 17.0.0.244 bisa menghabiskan satu inti CPU ketika bypass aktif.
**RS4 SmartPanel Lite 1.2** (`local.rs4.panel`) adalah tambahan opsional untuk Vector, terpisah dari ZIP KernelSU.
Pasang APK, aktifkan di Vector hanya untuk **SmartPanel** (`com.transsion.smartpanel`, pengguna 0), lalu restart HP.
Tetap gunakan sakelar bypass XArena seperti biasa.

Sejak 1.1 tugas pembaca suhu dilewati sejak awal jika perangkat `tran-auto-test` dipastikan tidak ada.
Lite juga menyaring efek LED belakang, tombol bahu, FlexButton, kipas magnetik dan pompa di dalam SmartPanel.
Untuk Ella dan Subtitle AI, filter bergantung pada aplikasi pendukung saat plugin dimuat. Lihat
[hasil pemeriksaan](SMARTPANEL.md#smartpanel-lite-12) dan [uji singkat](SMARTPANEL.md#uji-singkat).

Untuk membatalkan, nonaktifkan **RS4 SmartPanel Lite** di Vector, copot hanya APK `local.rs4.panel`, lalu restart.
Sakelar XArena dan jembatan driver RS4 tetap bisa digunakan.

## Tab AI

| Fitur | Di RS4 | Penjelasan |
| --- | --- | --- |
| Pengubah suara | Jalan karena modul, dicoba | Model suaranya dipasang modul, karena label berkas bawaannya salah |
| Pemicu Pintar, Perintah Suara AI | Belum dicoba | Perintah Suara AI berbeda dari Kontrol Suara untuk simulasi sentuh, yang sakelar dukungan ROM-nya mati |

## Yang tidak ditampilkan, dan memang benar begitu

Optimalisasi Sentuhan, Mode Esport, tombol bahu, frame rate ultra, dan kipas magnetik butuh perangkat keras atau layanan yang
tidak ada di RS4. XArena sudah menyembunyikannya sendiri.

Punya hasil berbeda, atau sudah mencoba salah satu yang belum? Tulis di
[Issues](https://github.com/Torrayz/rs4-xos-compat-pack/issues).

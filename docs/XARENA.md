# Fitur XArena di RS4

ROM ini berasal dari HP Transsion lain, jadi panel XArena menampilkan beberapa fitur yang perangkat kerasnya tidak ada di
RS4. Halaman ini merangkum mana yang jalan, mana yang jalan karena modul ini, dan mana yang hanya hiasan.

Isinya dibaca dari kode plugin XArena 17.0.0.244, lalu setiap tujuannya dicocokkan dengan layanan, driver, dan perangkat
keras di satu RS4 dengan layar FocalTech, Desember 2026. Yang ditandai "dicoba" pernah dijalankan langsung. Sisanya dinilai
dari jalurnya: lengkap sampai ujung, atau putus di tengah.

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
| Kunci panel notifikasi | | ✓ |
| Wi-Fi latensi rendah, utamakan data game | | ✓ |
| Anti salah sentuh | tidak sampai ke chip | ✓ |
| Respons sentuhan game | Mengikuti mode | WebUI → Gaming: Otomatis, Ringan, Cepat, Maks |

## Tab Kinerja

| Fitur | Di RS4 | Penjelasan |
| --- | --- | --- |
| Mode Hemat, Seimbang, Kinerja | Jalan karena modul, dicoba | XArena menyimpan pilihan dan mengirim satu pesan ke pengatur game Transsion. Yang mengubah CPU, batas panas, dan respons di RS4 adalah mesin gaming modul ini |
| Refresh rate, kecerahan, Wi-Fi | Jalan | Memakai fungsi sistem yang sama dengan Setelan |
| Pembersihan Memori | Jalan | Lebih keras daripada milik modul: aplikasi yang sedang bekerja di latar bisa ikut ditutup |
| Kontrol → Pencegahan Salah Sentuh | **Tidak berpengaruh** | Areanya sampai ke driver layar, lalu dibuang karena driver FT8057S tidak mengenal perintahnya. Pakai **Anti salah sentuh** dari modul |
| Kontrol → Kontrol Kemiringan | Jalurnya lengkap, belum dicoba | Memakai giroskop |
| Jaringan → pilih jaringan, pindai, latensi | Jalan | Gabungan dua Wi-Fi dan dua SIM tidak ditawarkan di chip ini |
| Kualitas Grafis → filter warna | Jalurnya lengkap | Perintahnya diterima oleh pengatur gambar MediaTek, dicoba tanpa mengubah warna. HDR dan resolusi super tidak ditawarkan di chip ini |

## Tab Alat

| Fitur | Di RS4 | Penjelasan |
| --- | --- | --- |
| Bypass charging | Jalan karena modul, dicoba | Driver aslinya tidak punya sakelar yang dicari XArena, dan panelnya membebani satu inti CPU. Modul memperbaiki keduanya |
| Jangan Ganggu | Jalan | Memakai Jangan Ganggu milik Android |
| Suara Imersif | Jalurnya lengkap, belum dicoba | Diolah oleh pemutar suara Android, dan pustakanya ada |
| Efek LED | **Tidak mungkin jalan** | RS4 tidak punya lampu LED. Yang ada hanya lampu layar dan motor getar |
| Main dengan layar mati, screenshot, rekam layar | Jalan | Fungsi sistem biasa |
| Kontroler Game | Belum dicoba | Butuh kontroler |
| Pilih & Cari | Belum dicoba | Butuh internet |
| Hitung Mundur Kebangkitan | Belum dicoba | |

## Tab AI

| Fitur | Di RS4 | Penjelasan |
| --- | --- | --- |
| Pengubah suara | Jalan karena modul, dicoba | Model suaranya dipasang modul, karena label berkas bawaannya salah |
| Pemicu Pintar, Perintah Suara AI | Belum dicoba | |

## Yang tidak ditampilkan, dan memang benar begitu

Optimalisasi Sentuhan, Mode Esport, tombol bahu, frame rate ultra, dan kipas magnetik butuh perangkat keras atau layanan yang
tidak ada di RS4. XArena sudah menyembunyikannya sendiri.

Punya hasil berbeda, atau sudah mencoba salah satu yang belum? Tulis di
[Issues](https://github.com/Torrayz/rs4-xos-compat-pack/issues).

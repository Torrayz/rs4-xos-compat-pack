# Ide optimasi RS4

Sembilan ide dicatat 31 Desember 2026, satu ditambahkan 1 Januari 2027. **Sepuluh rancangan, belum diimplementasikan
sebagai fitur Smart dan belum dijadwalkan.** Sebagian data dasarnya sudah ada di RS4 Doctor dan riwayat match.
Pantau daftar centang di [issue #12](https://github.com/Torrayz/rs4-xos-compat-pack/issues/12).

## Tiga ide yang disarankan lebih dulu

- **Adaptive Game Optimizer** — bandingkan beberapa pertandingan dari game dan target FPS yang sama untuk menyarankan setelan yang paling stabil.
- **Smart Thermal Prediction** — gunakan tren suhu dan riwayat FPS untuk memperkirakan risiko performa turun saat sesi panjang.
- **Self-Healing Engine** — kenali pekerja modul yang berhenti dan coba pulihkan secara terbatas saat HP siaga, di luar game.

## Ide lainnya

- **Smart Frame Pacing** — cari lonjakan waktu antarframe yang membuat game terasa patah meski rata-rata FPS tinggi.
- **Smart App Optimizer** — tandai aplikasi latar yang berulang kali sibuk bersamaan dengan penurunan FPS.
- **Smart Network Advisor** — bandingkan ping dan kestabilan SIM 1, SIM 2 dan Wi-Fi dari sesi sebelumnya. Pemilihan jaringan tetap manual.
- **Smart Charging Recovery** — catat arus baterai, tegangan dan arus adaptor, suhu serta status bypass sebelum dan sesudah kabel disambungkan ulang. Gunakan untuk menyelidiki [issue #10](https://github.com/Torrayz/rs4-xos-compat-pack/issues/10).
- **Smart Performance Score** — rangkum kelancaran, kestabilan FPS, suhu dan konsumsi baterai per pertandingan. Tampilkan dasar penilaian dan tandai data yang kurang.
- **Smart Maintenance** — tunda pekerjaan pemeliharaan sampai HP dingin, dicas, layar mati dan tidak ada game aktif.

## 10. Smart Health Check — kesehatan perangkat berkala

Usulan tambahan untuk **Beranda → RS4 Doctor**. Pemeriksaan **Kondisi** sekarang menampilkan keadaan sesaat.
Pemeriksaan berkala ini membandingkan perubahan dari waktu ke waktu.

- **Jadwal:** paling sering sekali per 7 hari, saat pekerja yang ada mendapati HP siaga, dingin, layar mati,
  sedang dicas dan tidak ada game atau bypass aktif. Jika belum cocok, tunda sampai kesempatan berikutnya.
  Jangan membangunkan HP, menambah timer, atau mengejar pemeriksaan yang terlewat. Sediakan cek manual saat siaga.
- **Baterai:** catat status pengaman, suhu, kejadian pengisian abnormal, serta siklus dan kapasitas jika valid.
  Pada RS4 ini `charge_full` dan `charge_full_design` terbaca 4.900.000 dan 490.000. Verifikasi satuan dan
  sumber sebelum menghitung kesehatan. `Good` bukan persentase kapasitas tersisa. Tandai data tak konsisten
  atau penghitung yang kembali ke nol sebagai **belum terverifikasi**.
- **RAM:** bandingkan tekanan memori (PSI), RAM tersedia, ZRAM dan kejadian kekurangan memori pada kondisi
  sebanding. RAM penuh saja tidak menunjukkan kerusakan fisik. Pisahkan sesi yang berbeda akibat reboot.
- **Hardware:** periksa keterbacaan sensor suhu baterai, papan dan chip, gangguan charger serta indikator
  keausan penyimpanan bila disediakan driver. Gunakan pembacaan pasif, tanpa uji beban atau pembersihan otomatis.
- **Hasil:** simpan lokal maksimal 12 ringkasan mingguan, sertakan tanggal, sumber, tren, dan saran jika
  masalah berulang. Bedakan data tidak tersedia dari kondisi normal. Proteksi suhu dan baterai tetap bekerja
  langsung, tanpa menunggu laporan mingguan.

## Prinsip desain

Pakai data dan pekerja yang sudah ada. Analisis berat berjalan lokal setelah pertandingan atau saat diminta.
Pertahankan pilihan bypass manual XArena, batas cas 90% dan proteksi suhu. Perubahan resolusi atau profil panas perlu persetujuan pengguna.

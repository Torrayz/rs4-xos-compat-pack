# Panduan pakai

Buka ReSukiSU → **Modul** → **RS4 XOS Compatibility Pack** → **WebUI**. Pindah halaman lewat dock di bawah atau usap ke
samping. Semua pilihan langsung berlaku kecuali ditulis lain.

## Pertama kali

1. **Beranda**: pastikan semua layanan bertanda hijau. Ketuk kartu **Main** untuk melihat apakah HP siap dipakai main.
2. **Gaming → Coba di layar**: overlay tampil 30 detik. Geser, ketuk, dan dorong ke tepi supaya hafal gerakannya.
3. Buka game dari ikon biasa. Mode performanya mengikuti XArena.

## Overlay

| Bentuk | Isi | Cara membukanya |
| --- | --- | --- |
| Tepi | Angka FPS saja | Dorong atau lempar versi mini ke tepi layar |
| Mini | FPS dan sampai empat info | Tarik dari tepi ke dalam |
| Lengkap | Grafik, CPU, GPU, RAM, suhu, baterai, ping, mode, tombol | Ketuk tepi atau mini |

Panel lengkap menutup sendiri setelah 25 detik, atau saat kamu mengetuk di luarnya. Pin supaya tetap terbuka.

**Tombol di panel**

| Tombol | Fungsi |
| --- | --- |
| Hemat · Seimbang · Performa | Mengganti mode XArena |
| Bypass | Baterai berhenti diisi selama main. Butuh adaptor minimal 18 W dan baterai minimal 20% |
| Senyap | Jangan ganggu sampai game ditutup |
| Kunci | Kunci panel notifikasi |
| Wi-Fi atau Data | Mengikuti jaringan yang dipakai: Wi-Fi latensi rendah, atau data seluler untuk game dulu |
| Bersih | Menutup aplikasi yang menganggur |

**Warna angka FPS**: hijau minimal 90% dari target, kuning minimal 70%, merah di bawah itu.
**Ping** adalah perkiraan dari koneksi TCP yang dibuka game, jadi bisa sedikit berbeda dari angka di dalam game.
**Sisa** dihitung dari pemakaian baterai beberapa menit terakhir.

Ukuran, kepekatan, isi versi mini, dan peringatan diatur di **Gaming → Sesuaikan**. Warnanya mengikuti palet di **Tema**.

## Kunci panel notifikasi

Aktif sendiri begitu game tampil, dan lepas begitu game ditutup atau layar mati.

- Satu usapan dari atas hanya memunculkan pesan kecil di atas layar.
- Usap **3 kali beruntun**, dengan jeda paling lama 2,5 detik, untuk membukanya. Dari sisi kiri terbuka notifikasi, dari sisi
  kanan terbuka pusat kontrol.
- Setelah kamu menutup panelnya, kuncinya terpasang lagi.
- Jumlah usapan bisa diganti 2, 3, atau 4 di **Gaming**. Matikan sementara lewat tombol **Kunci** di panel overlay.

Telepon masuk dan alarm tetap muncul seperti biasa. Game tetap menerima semua sentuhanmu.

## Saran dari match terakhir

Setelah match minimal 3 menit, buka **Gaming**. Kartu ini membaca penyebab FPS turun lalu memberi **satu** langkah saja,
karena mengubah banyak hal sekaligus membuat hasilnya tidak bisa dinilai.

1. Ketuk tombol sarannya, misalnya **Coba resolusi 80%**.
2. Buka ulang gamenya dan main seperti biasa.
3. Kembali ke sini. Muncul perbandingan FPS sebelum dan sesudahnya.

Yang dibandingkan hanya match dari game yang sama dengan setelan lain yang sama. Kalau tertulis "Belum terlihat bedanya",
kembalikan saja. Kalau match-nya masih sedikit, kartu ini mengatakannya.

## Resolusi game

Game digambar lebih kecil lalu dibesarkan ke layar penuh. GPU lebih ringan, gambar sedikit lebih lembut.

- Hanya untuk game, dan hanya game yang kamu pilih. Layar HP dan aplikasi lain tetap 720 × 1612.
- Berlaku setelah gamenya ditutup dan dibuka lagi.
- Kembalikan kapan saja lewat **Asli**.

## Otomatis saat main

<img src="preview/otomatis.webp" alt="Sakelar otomatis saat main" width="250" align="right">

| Sakelar | Bawaan | Catatan |
| --- | :---: | --- |
| Kenali semua game | Nyala | Matikan kalau hanya mau game yang ada di XArena |
| Wi-Fi latensi rendah | Nyala | Hemat daya Wi-Fi dimatikan selama main |
| Utamakan data untuk game | Mati | Memakai Penghemat Data Android. Pesan masuk bisa terlambat |
| Jangan ganggu | Mati | Telepon dan alarm mengikuti aturan prioritasmu |
| Longgarkan batas panas | Nyala | Lihat tabel di bawah |
| Tutup aplikasi latar | Nyala | Sekali di awal main, hanya yang benar-benar menganggur |
| Voice changer lebih cepat | Nyala | Jeda suara turun sekitar 0,1 detik |

| Mode XArena | CPU | Batas panas papan | Pengaman |
| --- | --- | --- | --- |
| Hemat Daya | Governor harian | Bawaan | Bawaan |
| Seimbang | Governor harian | Versi lite | Mundur di papan 55 °C atau baterai 46 °C |
| Performa | Kecepatan tertinggi | Dilonggarkan | Mundur di papan 58 °C atau baterai 48 °C |

## Kontrol

- **Profil** Irit, Seimbang, dan Gesit mengatur refresh rate, animasi, dan penghemat baterai sekaligus.
- **CPU harian** memilih governor di luar game. `sugov_ext` atau `schedutil` paling aman untuk sehari-hari.
- **DNS pribadi** dicek dulu. Kalau servernya tidak terjangkau, tidak ada yang diubah.
- **Bersihkan cache** dan semua menu daya selalu bertanya dulu.
- **Kernel dan Android** berisi tiga perbaikan yang bekerja di belakang. Biarkan menyala kecuali kamu sedang mencari
  penyebab masalah.

## Monitor

Grafik beban, suhu, dan daya yang bergerak langsung, isi memori, serta aplikasi yang paling banyak memakai CPU. **Sesi
baterai** membandingkan baterai dan suhu di dua waktu. WebUI boleh ditutup di antaranya.

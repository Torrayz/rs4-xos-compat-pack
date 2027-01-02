# Panduan pakai

Buka ReSukiSU → **Modul** → **RS4 XOS Compatibility Pack** → **WebUI**. Pindah halaman lewat dock di bawah atau usap ke
samping. Semua pilihan langsung berlaku kecuali ditulis lain.

## Pertama kali

1. **Beranda**: pastikan semua layanan bertanda hijau. Ketuk kartu **Main** untuk melihat apakah HP siap dipakai main.
2. **Gaming → Coba di layar**: overlay tampil 30 detik. Geser, ketuk, dan dorong ke tepi supaya hafal gerakannya.
3. Buka game dari ikon biasa. Mode performanya mengikuti XArena.

## Asisten RS4

Ketuk **?** di kanan judul untuk membaca fungsi, pilihan dan pengaruhnya pada HP. Bantuan tersedia tanpa internet.
Di **Beranda → RS4 Doctor**, pilih satu pemeriksaan. Tekan panah untuk mengambil sampel baru.

<details><summary>Contoh pemeriksaan RS4 Doctor (data simulasi)</summary>

<p align="center">
  <img src="preview/doctor.webp" alt="Hasil pemeriksaan kondisi HP" width="320">
</p>

</details>

- **Kondisi**: suhu chip, papan dan baterai, arus bersih, RAM, ruang penyimpanan dan layanan. Jika daya turun
  selama sedikitnya semenit saat dicas tanpa jeda, kurangi beban lalu periksa suhu dan kabel. Satu angka arus negatif
  belum membuktikan kerusakan. Saat batas cas tercapai atau bypass aktif, pengisian bisa berhenti secara normal.
  Saat mengisi, cek mode cas dan tegangan adaptor. **Hiper** di animasi pengisian XOS adalah pilihan paling cepat.
  Daya sebenarnya mengikuti suhu, persentase baterai, adaptor, kabel, dan pemakaian HP. Setelah kabel dicabut dan
  disambungkan lagi, **Pemulihan cas** membandingkan arus baterai, tegangan adaptor, suhu, mode dan jeda driver.
  RS4 perlu melihat kabel terlepas dan mendapat tiga sampel stabil di tiap sisi. Sambung ulang yang sangat
  cepat bisa terlewat. Arus baterai dipengaruhi juga oleh beban HP.
- **SIM**: lihat jalur internet, kekuatan sinyal dan layanan suara kedua kartu. Jika IMS suara belum terdaftar,
  jaringan otomatis memberi kesempatan telepon beralih ke 2G. Jalur IMS terpisah bukan bukti potong pulsa.
- **Tidur**: bagian waktu layar mati saat CPU tertidur, dari statistik baterai Android. Angka ini menggabungkan
  beberapa sesi, bukan pengukuran satu malam. Untuk satu periode, pakai **Monitor → Sesi baterai**.
- **Game**: ringkasan hingga lima match sebanding, minimal tiga menit. Cek FPS saat target tertinggi, skor
  (maksimal 100, atau 90 jika charger sempat terhubung), jeda frame dan perkiraan suhu papan dari akhir sesi. Riwayat
  lama bisa belum cukup untuk skor. Aplikasi yang sibuk saat FPS turun belum tentu penyebabnya. Perbandingan
  Wi-Fi/SIM 1/SIM 2 memakai estimasi waktu bolak-balik TCP, bukan ping server game. Pemilihan jaringan tetap manual.
- **Kesehatan**: ringkasan mingguan berisi baterai, pengisian, RAM/tekanan memori, sensor suhu dan indikator keausan
  penyimpanan. Pemeriksaan otomatis berjalan paling sering sekali per 7 hari, hanya saat HP siaga, dingin, dicas,
  layar mati dan tanpa game atau bypass; kalau belum cocok, ditunda tanpa alarm tambahan. Maksimal 12 ringkasan
  mingguan disimpan lokal. Tekan **Periksa sekarang** di luar game saat jeda pengisian tidak aktif. Cek ini hanya
  mengganti hasil manual terakhir. Data yang tidak
  tersedia atau belum terverifikasi ditandai, bukan dianggap normal. Satuan `charge_full` dan `charge_full_design`
  di HP ini belum konsisten sehingga kapasitas belum diverifikasi; `Good` bukan sisa kapasitas.

## Otomasi

Keduanya di **Kontrol → Otomasi**, awalnya mati. **Hemat di 15%** meminta penghemat daya Android sekali saat daya
rendah, di luar game dan tanpa charger. Jika kamu mematikannya, baru dicoba lagi setelah daya naik di atas 15%.
**Tema malam RS4** memakai gelap saat RS4 dibuka pukul 19.00 sampai sebelum 06.00. Mode Hitam tetap Hitam.

## Respons sentuhan

Saat main, ketuk **FPS → Alat → Sentuhan**. Pilihannya sama dengan **Gaming → Respons sentuhan** di WebUI.
Kalau respons sekarang sudah pas, biarkan **Auto** (Otomatis).

| Pilihan | Cara kerja |
| --- | --- |
| Otomatis | Ringan saat Seimbang, Maks saat Performa. Sama seperti v3.3 |
| Ringan | Prioritas standar Seimbang, lebih leluasa menghemat daya |
| Cepat | Prioritas input di antara Ringan dan Maks |
| Maks | Prioritas input seperti Performa, bisa lebih boros |

Pilihan disimpan untuk semua game. Hemat Daya atau XArena yang dimatikan untuk game terdaftar tetap memakai bawaan.
Keluar game atau mematikan layar memulihkan prioritas input dan permintaan waktu bangun CPU. Angka µs
menunjukkan permintaan waktu bangun CPU, bukan waktu dari sentuhan sampai gambar berubah. Sensitivitas dan Hz panel tetap.

## Log diagnostik

1. Buka ikon **RS4** atau WebUI modul, lalu ketuk **Log diagnostik** di bawah **Layanan modul** pada Beranda atau di **Tema**.
2. Pilih **Masalah** untuk melihat peringatan dan kegagalan. **Modul** mencakup WebUI. **APK RS4** hanya menampilkan
   kejadian aplikasi. Ketuk tombol perbarui untuk memuat kejadian terbaru.
3. Ketuk **Salin tampilan** untuk menyalin hasil filter. Saat melaporkan bug, sertakan apa yang kamu lakukan dan waktunya.

Pilih **Semua** untuk melihat apakah masalah sudah pulih. **Info** bisa berarti perintah baru dikirim.
**Berhasil** berlaku untuk langkah yang tertulis. **Peringatan** menjelaskan gangguan atau tindakan pengaman,
sedangkan **Gagal** menunjukkan langkah yang gagal atau tidak bisa diverifikasi.

Contohnya, **sakelar XArena ON** berarti pilihan tersimpan. Saat game dan charger aktif, RS4 memeriksa apakah
driver menerima jeda, lalu memeriksa arus baterai. **Sakelar OFF** dan **charger tidak terhubung** adalah kondisi
normal. Jika pengaman melepas jeda, satu pesan memuat pemicu dan hasilnya. Untuk SmartPanel, cek catatan berikutnya
yang menunjukkan apakah beban CPU turun. Saat mengirim laporan, salin **Semua** agar hasilnya ikut terbaca.

Jika dashboard sulit dibuka, tekan lama ikon RS4 → **Log APK RS4** di launcher yang mendukung pintasan. Aplikasi juga
menawarkan catatannya saat modul tidak menjawab. Log disimpan di HP. **Hapus semua** berlaku untuk semua filter,
tanpa menghapus setelan atau riwayat match. Log tidak tampil di overlay FPS.

## Overlay

| Bentuk | Isi | Cara membukanya |
| --- | --- | --- |
| Tepi | Angka FPS saja | Dorong atau lempar versi mini ke tepi layar |
| Mini | FPS dan sampai empat info | Tarik dari tepi ke dalam |
| Panel | Lima halaman kecil di bawah ini | Ketuk tepi atau mini |

Panel menutup sendiri setelah 25 detik, atau saat kamu mengetuk di luarnya. Pin supaya tetap terbuka. Pindah halaman dengan
mengetuk ikon di sisinya atau menggeser ke samping. Halaman terakhir diingat selama gamenya terbuka.

| Halaman | Isi |
| --- | --- |
| **FPS** | FPS sekarang, ping, mode XArena yang sedang aktif, grafik satu menit, rata-rata, terendah, dan persen waktu stabil |
| **Kondisi** | CPU, GPU, RAM, suhu chip dan papan, beban tiap inti, baterai, daya, dan sisa waktu main |
| **Alat** | Kunci panel, 2/3/4 usapan, Wi-Fi responsif atau utamakan data, anti salah sentuh, dan respons sentuhan |
| **Tampil** | Ukuran, kepekatan latar, interval 1/2/3 detik, peringatan, dan apakah overlay ikut terlihat di rekaman dan tangkapan layar |
| **Mini** | Ketuk CPU, GPU, suhu chip/papan, baterai, RAM bebas, daya, target FPS atau ping. Angka kecil menunjukkan urutan |

**Contoh saat main:** ketuk FPS → **Mini**. Lepas info yang tidak perlu, lalu ketuk GPU, suhu papan,
baterai dan ping. Pilih **Lihat mini**. Kalau sudah ada empat pilihan, lepas satu sebelum menambah.
FPS selalu ada, termasuk jika semua info dilepas. Untuk tampilan lebih ringan pilih **Tampil → Interval → 2 dtk**.

Di **Alat**, nyalakan kunci panel untuk memilih jumlah usapan. Respons sentuhan mengikuti pilihan
pada siklus game berikutnya di **Seimbang** dan **Performa**. **Auto** mengikuti mode XArena:
Ringan di Seimbang, Maks di Performa. Pilihan sentuhan dan tampilan tersimpan seperti di WebUI.
Prioritas input khusus game dilepas saat keluar. Tombol jaringan hanya untuk sesi ini dan mengikuti
koneksi saat Alat dibuka. Penghemat data yang sudah dinyalakan pengguna tetap milik pengguna.

Mode, bypass, jangan ganggu, dan pembersihan memori diatur dari panel **XArena**. Pembagiannya ada di [XARENA.md](XARENA.md).
Bypass butuh adaptor minimal 18 W dan baterai minimal 20%.

**Warna angka FPS**: hijau minimal 90% dari target, kuning minimal 70%, merah di bawah itu.
**Ping** adalah perkiraan dari koneksi TCP yang dibuka game, jadi bisa sedikit berbeda dari angka di dalam game.
**Sisa** dihitung dari pemakaian baterai beberapa menit terakhir.

Pilihan overlay juga tersedia di **Gaming → Sesuaikan**. Warnanya mengikuti palet di **Tema**.
Persentase kepekatan berlaku penuh di Tepi dan Mini. Latar panel tetap lebih pekat agar teks terbaca.
**Peringatan** hanya mengatur pesan overlay. **Ikut rekaman** mengatur visibilitas, bukan memulai perekaman.

## Kunci panel notifikasi

Aktif sendiri begitu game tampil, dan lepas begitu game ditutup atau layar mati.

- Satu usapan dari atas hanya memunculkan pesan kecil di atas layar.
- Usap **3 kali beruntun**, dengan jeda paling lama 2,5 detik, untuk membukanya. Dari sisi kiri terbuka notifikasi, dari sisi
  kanan terbuka pusat kontrol.
- Setelah kamu menutup panelnya, kuncinya terpasang lagi.
- Pilih 2, 3, atau 4 usapan di **Alat** atau **Gaming**. Pilihan jumlah usapan dan sakelar kunci disimpan.

Telepon masuk dan alarm tetap muncul seperti biasa. Game tetap menerima semua sentuhanmu.

## Anti salah sentuh

Chip layar bisa mengabaikan telapak yang menempel di sisi kiri dan kanan saat HP dipegang mendatar, asal diberi tahu arah
layarnya. ROM ini tidak pernah memberi tahu, jadi yang dijaga selalu dua sisi untuk posisi tegak.

1. Nyalakan di halaman **Alat** saat berada di dalam game, atau di **Gaming**.
2. Main satu match seperti biasa. Perhatikan tombol yang letaknya paling pinggir.
3. Kalau ada tombol yang jadi susah ditekan, matikan lagi. Berlaku saat itu juga.

Kembali ke bawaan begitu game ditutup. Sakelarnya tidak muncul di RS4 dengan layar jenis lain, yang chip-nya berbeda.

## Widget beranda

<img src="preview/widget.webp" alt="Widget beranda" width="430" align="right">

1. Buka WebUI → **Tema → Widget beranda**, pilih ukuran, lalu **Pasang di beranda**.
2. Launcher menampilkan jendela kecil. Ketuk **Tambahkan**.
3. Tekan lama widgetnya untuk memindah atau mengubah ukuran. Isinya menyesuaikan.

| Bagian | Isi | Kalau diketuk |
| --- | --- | --- |
| Baterai | Persen, daya, sisa waktu biasa, dan sisa waktu kalau dipakai main | Buka dashboard |
| Suhu dan RAM | Baterai, chip, RAM bebas | Buka Monitor |
| Match terakhir | FPS rata-rata, game, lama main, grafik | Buka Gaming |
| Tombol | Overlay FPS, kunci panel, bypass, tutup aplikasi latar | Langsung dikerjakan |

- **Latar kaca** mengambil warna wallpaper di belakang kartunya. Setelah ganti wallpaper, warnanya menyusul beberapa
  detik sesudah kamu kembali ke beranda. Wallpaper bergerak memakai latar pekat.
- **Sisa waktu** adalah rata-rata pemakaianmu, termasuk saat HP tidur. Hari pertama masih kasar.
- **Ikon RS4** di laci aplikasi membuka dashboard langsung.
- Kalau tertulis "Modul tidak menjawab", modulnya nonaktif atau HP belum selesai menyala.
- **Hapus** di halaman yang sama mencopot widget beserta aplikasinya.

## Saran dari match terakhir

Setelah match minimal 3 menit, buka **Gaming**. Kartu ini membaca kondisi saat FPS turun dan memberi paling banyak
**satu** langkah. Untuk saran adaptif perlu minimal dua match per setelan. Samakan game, target FPS, mode XArena,
profil Android, respons sentuhan dan kondisi daya. Sesi campuran tidak dipakai untuk memilih setelan.

**Kalau kamu cabut-pasang charger**, buka **Gaming → Riwayat match** atau **RS4 Doctor → Game**.
Saat data cukup, **Daya campuran** tetap menilai FPS, jeda frame dan suhu dari 90 poin. Tidak ada
pengurangan karena memakai charger. Sepuluh poin konsumsi hanya berlaku saat main sepenuhnya dengan baterai.
Jika kabel tetap terpasang tetapi permintaan jeda berganti, tertulis **Jeda pengisian berubah**.
Jumlah sampel menunjukkan berapa kali kondisi itu terbaca, bukan berapa kali kamu mencabut kabel.

Jika ada tombol saran:

1. Ketuk tombol sarannya, misalnya **Coba resolusi 80%**. Baca perubahan, lalu konfirmasi atau batalkan.
2. Buka ulang gamenya dan main seperti biasa.
3. Kembali ke sini. Muncul perbandingan FPS sebelum dan sesudahnya.

Yang dibandingkan hanya match dari game yang sama dengan setelan lain yang sama. Kalau tertulis "Belum terlihat bedanya",
kembalikan saja. Kalau match-nya masih sedikit, kartu ini mengatakannya.

## Resolusi game

Jika game mengikuti skala Android, gambar dibuat lebih kecil lalu diperbesar ke layar penuh. GPU bisa lebih ringan,
gambar sedikit lebih lembut. **Standar** berarti skala khusus tidak terpilih, meski Android masih menyimpan misalnya 80%.
RS4 menampilkan profil Android; ukuran gambar di dalam game belum diukur.

- Hanya untuk game, dan hanya game yang kamu pilih. Layar HP dan aplikasi lain tetap 720 × 1612.
- Berlaku setelah gamenya ditutup dan dibuka lagi.
- Kembalikan kapan saja lewat **Asli**.

## Renderer per game

Keluar dari game, lalu buka **aplikasi RS4 → Gaming → Renderer per game**, tepat di bawah Resolusi game.
Kalau game belum muncul, buka sekali dulu. Daftar ini hanya memuat game yang dikenali Android.

| Pilihan | Kapan dipakai |
|---|---|
| **Bawaan** | Titik awal. Android memilih driver. Pilih lagi jika gambar bermasalah atau game gagal dibuka. |
| **GLES Mali** | Gunakan driver OpenGL ES Mali secara langsung. Di RS4 hasilnya bisa sama dengan Bawaan. |
| **ANGLE** | Coba jalur OpenGL ES lewat Vulkan. Sebagian game bisa lebih lancar, sebagian bisa lebih lambat. |

Ketuk pilihan pada game yang kamu inginkan, periksa nama game, lalu konfirmasi. **Tutup game sepenuhnya dan buka
lagi**. Kembali dari layar aplikasi terbaru bisa melanjutkan proses lama. Tombol ini hanya ada di aplikasi RS4.
Vulkan asli dipilih oleh game. Skia untuk antarmuka Android bukan pilihan renderer game di sini.

Tombol yang disorot adalah **pilihan tersimpan**. **Jejak GPU Android** bisa mencakup beberapa sesi atau bagian
lain dari aplikasi. Kalau tertulis *belum ada data*, Android belum memberi bukti yang cukup.
Untuk membandingkan, putar adegan yang sama pada resolusi, mode XArena dan kondisi daya yang sama.
Periksa FPS serta jeda frame di Riwayat match.

## Otomatis saat main

<img src="preview/otomatis.webp" alt="Sakelar otomatis saat main" width="250" align="right">

| Sakelar | Bawaan | Catatan |
| --- | :---: | --- |
| Kenali semua game | Nyala | Matikan kalau hanya mau game yang ada di XArena |
| Wi-Fi latensi rendah | Nyala | Hemat daya Wi-Fi dimatikan selama main |
| Utamakan data untuk game | Mati | Memakai Penghemat Data Android. Pesan masuk bisa terlambat |
| Jangan ganggu | Mati | Telepon dan alarm mengikuti aturan prioritasmu |
| Anti salah sentuh | Mati | Lihat penjelasan di atas |
| Longgarkan batas panas | Nyala | Lihat tabel di bawah |
| Performa XOS untuk MLBB | Mati | Khusus Mobile Legends. Restart HP setelah mengubah pilihan |
| Tutup aplikasi latar | Nyala | Sekali di awal main, hanya yang benar-benar menganggur |
| Voice changer lebih cepat | Nyala | Jeda suara turun sekitar 0,1 detik |

| Mode XArena | CPU | Profil MediaTek | Pengaman |
| --- | --- | --- | --- |
| Hemat Daya | Governor harian | Bawaan | Bawaan |
| Seimbang | Governor harian | Versi lite | Mundur di papan 55 °C atau baterai 46 °C |
| Performa | Bisa meminta kecepatan tertinggi | Performa RS4 | Mundur di papan 58 °C atau baterai 48 °C |

**Saat XOS atau kernel membatasi karena panas**, RS4 melepas dorongan CPU dan GPU. Setelah sinyal reda
selama lima detik, bantuan bisa kembali jika FPS kurang. XOS menentukan kapan layar boleh naik lagi.
Sakelar **Longgarkan batas panas** mengatur profil MediaTek yang menaikkan target minimum chip, ambang
papan dan beberapa peringatan suhu bodi Android. Mematikannya mengembalikan profil vendor.

**Performa XOS untuk MLBB** adalah pilihan terpisah. Saat XOS membaca mode Performa, aturan ini meminta
pembatasan layar pada suhu papan 54 °C, dibandingkan 52 °C di aturan game umum. Pengaturan CPU juga berbeda.
HP bisa lebih panas dan lebih boros. Ini bukan batas suhu baterai atau jaminan 120 FPS.

1. Nyalakan sakelar di **Gaming → Otomatis saat main**, lalu restart HP.
2. Di **Gaming → Mesin gaming**, cek **Aturan MLBB dimuat XOS**. Jika masih tertulis *Game umum 52 °C*,
   XOS belum memuat perubahan. *Belum terverifikasi* berarti datanya tidak lengkap.
3. Dengan **Performa** tersimpan di XArena, buka MLBB layar penuh selama sekitar satu menit tanpa mengganti mode.
   Jika XOS masih membaca mode 0, RS4 bisa meminta pembacaan ulang sekali dalam sesi itu. Fitur baca ulang
   memerlukan APK RS4 1.2.3 atau lebih baru dari [Widget beranda](#widget-beranda). Tidak perlu membuka
   aplikasi saat main. Jika APK tidak terpasang, pemetaan tetap ada tetapi tidak ada permintaan baca ulang.
   Di **Log diagnostik → Modul**, cari `scene_game_performance_mode` bersama `depan=game`, `mode=2`
   dan `multi=false`. Itulah bukti profil Performa terpilih. Mode lain memakai aturan game umum.
4. Untuk mengembalikan pilihan asli, matikan sakelar **Performa XOS untuk MLBB** dan restart HP lagi.

**Main sambil mengisi:** setelah tiga sampel mendekati target, CPU boleh kembali mengikuti beban.
RS4 menunda penyiapan aplikasi otomatis sampai suhu papan dan baterai di bawah 40 °C, HP dicas, layar mati,
tanpa game atau bypass aktif. Pilihan mode cas, batas pengisian, sakelar bypass dan proteksi arus serta suhu tetap
milik sistem dan pengguna. Saat siaga, RS4 juga dapat memulihkan mesin gaming atau pekerja widget yang berhenti.
Cek hasil verifikasinya di **Log diagnostik**.

**Riwayat match → Target dan batas panas** membedakan sinyal XOS dari pembatasan CPU/GPU. Misalnya,
60 dari target 60 tetap dihitung dekat target. Karena itu periksa juga berapa kali target turun dari
90 FPS atau lebih ke 60 FPS atau kurang. Angka ini bisa ikut menghitung lobi. Lihat **Log diagnostik →
Modul** untuk mode layar dan aturan TranUSF yang terbaca pada saat perubahan.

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

# Fitur Smart RS4

Kandidat [PR #17](https://github.com/Torrayz/rs4-xos-compat-pack/pull/17) untuk
[issue #12](https://github.com/Torrayz/rs4-xos-compat-pack/issues/12), di atas `rs4/hud-live-controls`.
Analisis berjalan di HP. Buka **Gaming** untuk saran dan **RS4 Doctor → Game** untuk menilai buktinya.
**Kondisi** membaca keadaan sesaat; **Kesehatan** menampilkan laporan tersimpan.

## Riwayat dan kelancaran

`gaming/history.sh` menyimpan hingga 30 ringkasan dan 5 log rinci. [Format riwayat](TEKNIS.md#riwayat-dan-saran-match)
mempertahankan baris lama. `D` dapat diakhiri slot SIM, sedangkan `V`, `F`, `G` dan `A` adalah baris tambahan
berversi. Tidak ada penulisan ulang riwayat lama. Header `M` yang rusak tetap memutus sesi sebelumnya.
Pembaca melewati kolom tidak valid, menolak duplikasi untuk penilaian, dan memisahkan data hilang dari nol.

- **Smart Frame Pacing.** `H` menunjukkan rentang histogram SurfaceFlinger yang berisi jeda ≥50 ms.
  `F` menambahkan jumlah frame, detik terukur, jeda ≥100 ms dan jumlah frame lebih lambat dari dua interval
  target puncak. Angka terakhir hanya ditampilkan bila target tetap. Cakupan memadai memerlukan ≥70% durasi
  tercatat dan sedikitnya 5 frame per detik tercakup. Laju memakai detik yang benar-benar terukur. Pembagian
  awal/tengah/akhir (15/70/15%) memakai titik tengah rentang, bukan waktu tepat tiap jeda atau penanda lobi.
  Waktu pertama sampai terakhir pada `H` saja tidak menjamin histogram lengkap.
- **Smart Performance Score.** Minimal 3 menit, 8 sampel FPS valid per menit, histogram memadai, 1% terendah,
  kedua suhu dan ≥80% siklus batas kernel terbaca. Skor menjumlahkan poin berikut, tiap komponen dibatasi
  antara nol dan bobotnya. Rincian menampilkan poin yang diperoleh dan bobot maksimum tiap komponen.
  Total dibulatkan setelah semua komponen dijumlahkan.

  | Kondisi yang terbaca | Hasil |
  | --- | --- |
  | Seluruh sesi tanpa charger, arus keluar cukup terukur | `/100`, termasuk konsumsi |
  | Charger terhubung sepanjang sesi, baik dengan maupun tanpa permintaan jeda | `/90`, tanpa konsumsi |
  | Charger terhubung sebagian sesi atau permintaan jeda berubah | `/90`, tanpa konsumsi. Hanya untuk sesi itu |
  | Status daya tidak pasti, catatan bertentangan, data inti kurang, atau arus tidak cukup pada sesi baterai saja | Skor ditahan beserta alasannya |

  `powerMode()` mencocokkan jumlah sampel `V` dengan persentase bulat ke bawah di `D`. Satu dari 144
  sampel terhubung tetap **daya campuran**, walaupun `D` menulis 0%. Angka jeda menghitung sampel
  saat driver diminta menjeda pengisian. Angka itu tidak menunjukkan jumlah cabut-pasang, pemilik permintaan
  atau durasi bypass. Riwayat tidak memuat urutan sumber daya, jadi FPS tidak dipisahkan per sumber.
  Arus yang tercatat saat kabel lepas hanya mewakili bagian itu. WebUI tidak memakainya untuk menaksir
  sisa waktu main dari sesi campuran.

  `powerGroup()` hanya meloloskan kondisi daya tetap untuk perbandingan setelan dan perkiraan suhu.
  Dua sesi campuran dengan proporsi yang sama belum tentu sebanding. Skor `/90` tidak dikonversi menjadi
  poin dari 100; hanya kategori seperti **Baik** yang relatif terhadap bobot tersedia.

  | Komponen | Poin maksimum | Dasar |
  | --- | ---: | --- |
  | FPS rendah | 35 | Bagian sampel yang mencapai ≥90% target saat itu |
  | Rata-rata FPS | 10 | Rasio terhadap target rata-rata |
  | 1% terendah | 15 | Rasio FPS rendah dari histogram terhadap target rata-rata |
  | Jeda | 15 | Dari 100%, kurangi 8 poin persentase per jeda ≥50 ms per menit |
  | Suhu dan kernel | 15 | Separuh dari porsi batas kernel, separuh dari kelebihan suhu tertinggi: papan di atas 46 °C dibagi 12 atau baterai di atas 40 °C dibagi 8 |
  | Konsumsi | 10 | Rata-rata arus keluar saat memakai baterai, ≥80% sampel; mulai berkurang di atas 400 mA, nol di 1.500 mA |

  Bobot ini aturan penilaian lokal, bukan ambang keselamatan. `M` berisi **target rata-rata**; lihat `G`
  untuk FPS ketika target mencapai puncak. Permintaan layar XOS tidak mengurangi skor. Siklus XOS yang
  tidak terbaca hanya dikeluarkan dari pembagi XOS; hal yang sama berlaku terpisah untuk kernel.
- **Smart Thermal Prediction.** Minimal 8 menit, 9 titik `P`, target dan daya tetap. Ambil median puncak suhu
  papan `ap_ntc` dan rata-rata FPS per titik dalam tiga kelompok terakhir. Tren naik harus konsisten, ≥0,08 °C
  per menit dan ≤1 °C per menit. Lompatan >3 °C antar titik, pembalikan tren, perubahan beban besar atau
  konteks campuran membatalkan perkiraan. Proyeksi paling lama 5 menit dari **akhir sesi**. Baterai, tren FPS
  dan riwayat batas kernel ikut memberi konteks. Ini bukan suhu sekarang atau waktu pasti throttling.
- **Smart App Optimizer.** Untuk maksimal 15 sesi game yang sama, cari aktivitas berulang pada rentang
  dengan jeda sekaligus FPS <90% target. `S` menunjukkan jumlah per kategori, bisa meliputi beberapa UID.
  `A` hanya untuk UID teratas yang unik dan terkait satu paket, termasuk jumlah rentang dengan FPS rendah.
  Perlu sedikitnya dua sesi sebelum nama ditampilkan sebagai pola. Korelasi tidak membuktikan sebab.

## Saran dan jaringan

- **Adaptive Game Optimizer.** `advise()` di `webroot/ui/gaming.js` memberi satu saran. `adaptivePlan()` di `smart.js`
  membandingkan resolusi, profil panas MediaTek atau penutupan aplikasi latar, **satu perubahan** setiap kali.
  Syaratnya: game dan target tetap, mode XArena, sentuhan, profil Android dan daya sebanding, durasi berbeda
  paling banyak dua kali lipat, skor dengan bobot sama dan sedikitnya dua sesi per pilihan. Selisih median
  minimal 6 poin, rentang skor tidak tumpang tindih, FPS tidak turun dan porsi sampel FPS rendah tidak naik.
  Keyakinan tinggi perlu ≥4 sesi tiap sisi dan jarak antarrentang ≥6 poin.

  Setelah pilihan renderer diubah di RS4, Gaming dan Doctor membaca waktu perubahan terakhir untuk game itu.
  Sesi yang dimulai sebelum atau pada detik tersebut tetap punya riwayat dan skor, tetapi dilewati untuk
  perbandingan setelan, pola aplikasi latar, jaringan dan perkiraan suhu. Jejak GPU Android tidak dipakai
  sebagai bukti renderer per sesi.

  Untuk uji awal, dua sesi serupa dengan GPU penuh pada mayoritas sampel FPS rendah dapat menawarkan **uji**
  skala lebih kecil bila belum ada pembanding. Satu sesi tidak cukup untuk menaikkan resolusi. Tombol saran
  memerlukan data Gaming, kontrol dan dukungan game yang segar. Setelah konfirmasi, halaman membaca ulang
  mode XArena saat ini, status game, profil Android, sentuhan dan suhu. Saran yang berubah dibatalkan.
  Saran menambah beban ditunda saat suhu papan ≥50 °C, baterai ≥43 °C
  atau sensor tidak terbaca. `thermal stock` memakai profil bawaan; `thermal open` membuka profil RS4.
  Keduanya terpisah dari **Performa XOS untuk MLBB**. Pilihan langsung resolusi dan profil panas juga meminta
  konfirmasi. Untuk membatalkan perubahan, pilih lagi nilai sebelumnya di Gaming.
- **Smart Network Advisor.** Saat awal sesi, pembacaan histogram dan akhir sesi, `route_sample()` memeriksa
  antarmuka lewat `/proc/net/route`. Saat keluar, bila ada data RTT, `internet_path()` mencocokkan jaringan
  utama tervalidasi dengan antarmuka, waktu pembuatan jaringan dan, bila seluler, slot SIM. Nomor langganan
  hanya diproses sementara di `awk`. Pilihan SIM data bawaan bukan bukti jalur aktif. VPN, jalur ambigu,
  perpindahan teramati dan sesi yang dilanjutkan dilewati. Perubahan singkat antarsampel bisa tidak terlihat.

  `Ping.java` mengukur estimasi RTT **TCP**, bukan ping UDP MLBB. `networkReport()` membandingkan median
  P50 per sesi dan median selisih P90−P50, bukan maksimum atau frekuensi lonjakan. Peringkat perlu dua jalur,
  masing-masing ≥2 sesi game yang sama, ≥3 menit dan ≥20 sampel per sesi. Selisih <10 ms tidak diperingkat.
  Pemilihan Wi-Fi/SIM 1/SIM 2 tetap manual.

## Pengisian dan pekerjaan saat siaga

- **Smart Charging Recovery.** `charging/recovery.sh` memakai siklus `bridge.sh`, tanpa menulis ke driver. Satu sampel
  setiap ≥30 detik saat terhubung, tiga sampel dengan mode, kecepatan, status jeda dan pembatasan yang sama
  di tiap sisi sambung ulang. Bandingkan median arus **baterai** dan nilai akhir VBUS, suhu, kapasitas,
  mode dan jeda. `ADC_Charging_Current` tidak dipakai sebagai arus adaptor. Jeda pengambilan >60 detik,
  kabel terlepas >180 detik, jendela kedua belum lengkap setelah 180 detik atau pembacaan gagal membatalkan
  pasangan. Sambung ulang di antara dua siklus bisa terlewat. Dekat batas cas XOS, saat jeda driver, baterai
  panas, mode berbeda atau pembatasan suhu aktif, arus tidak dinilai. Hasil diterbitkan di luar game.
- **Self-Healing Engine.** Saat layar mati, suhu papan dan baterai <40 °C, kesehatan baterai `Good`, tanpa
  game, permintaan bypass maupun boot tertunda, `charging/idle.sh` memeriksa `focus.sh` dan `widget.sh run`.
  Widget memerlukan aplikasi terpasang dan `widget.sum`. Pemeriksaan memakai PID, seluruh argumen cmdline
  dan fd 0 yang menunjuk lock pekerja. Lock masih dipegang berarti tunggu. Paling banyak tiga percobaan
  per pekerja per boot, jeda 10 lalu 20 menit. Anggaran di `/dev` bertahan jika bridge dimulai ulang.
  Verifikasi pada siklus siaga berikutnya setelah ≥15 detik; lihat **Log diagnostik**. Bridge tidak dapat
  memulihkan dirinya sendiri. Pekerja hidup tidak dimatikan.
- **Smart Maintenance.** Selain syarat siaga, charger harus terhubung. `appcode.sh auto` memeriksa ulang
  sebelum meminta daftar ART dan di antara aplikasi: termasuk pilihan pengguna, penanda game, mode global
  XArena, gate 0, kapasitas ≥20% dan arus −100 sampai <1.000 mA. Pekerjaan ART yang sedang berjalan tidak
  diputus di tengah. Catatan `rest` menunjukkan permintaan, bukan konfirmasi hasil kompilasi.
- **Smart Health Check.** `smart.sh health auto` menunggu kondisi siaga dan charger. Maksimal sekali per
  604.800 detik, dengan pemeriksaan jam, uptime pada boot yang sama dan syarat siaga sebelum penyimpanan.
  `manual` bisa dijalankan tanpa charger, di luar game dan bypass. `report` hanya membaca. Data disimpan di
  `/data/adb/rs4-compat-settings/health/` dengan `flock`, berkas 0600 dan penggantian atomik. Maksimal 12
  ringkasan mingguan valid; `manual.txt` terpisah dan tidak mengganti jadwal maupun pembanding mingguan.

  `health/check.sh` mengatur syarat, urutan dan penilaian. `health/store.sh` memvalidasi laporan, membaca
  pembanding mingguan dan mengatur retensi. Hanya pemeriksaan baru yang memuat `health/power.sh`
  (baterai dan pengisian) serta `health/system.sh` (memori, sensor dan UFS).

  Bandingkan siklus, suhu dan kapasitas bila satuannya konsisten. Selisih kapasitas >15% dari desain,
  desain di luar 3.000–6.000 mAh atau penghitung siklus yang turun perlu verifikasi. `Good` bukan persentase
  kesehatan. OOM dan compaction hanya dibandingkan dalam boot yang sama. RAM tersedia, PSI dan ZRAM
  dibandingkan antarcek otomatis dalam boot itu. Angka ZRAM dihitung di `awk` agar tidak meluap di mksh.
  Indeks keausan UFS dibandingkan per deskriptor, termasuk lintas boot. Tekanan memori bukan diagnosis
  kerusakan fisik. Sensor hilang atau tidak lazim ditandai.

## Verifikasi dan biaya

- `tests/ui.js` memakai jawaban dari staging terpisah dan mensimulasikan penulisan. Tes mencakup skor,
  data lama/rusak, tren, perbandingan, kedua arah profil panas, pembatalan dan perubahan selama dialog.
  `tests/ui/power.js` menguji sesi baterai, sambung singkat, perubahan jeda, arus parsial dan data yang bertentangan.
  `tests/turbo.sh`, `tests/bridge.sh`, `tests/apps.sh` dan `tests/smart.sh` memakai data uji tanpa root.
  Jalankan `bash tests/run.sh`, `bash build.sh` dan `git diff --check`.
- **Uji ulang log lama**, bukan laga dengan kandidat: dari 613 sampel FPS dalam 52 menit, 560 bertarget 120.
  Rata-rata di bagian itu 115,94 FPS. Histogram mencatat 822 jeda ≥50 ms. Dua UID bersama-sama terkait
  30 jeda kategori latar, yang teratas 29. Tidak ada rentang itu yang juga memiliki sampel FPS rendah.
  Data lama tidak cukup untuk memberi skor atau memilih setelan.
- **Pembacaan pasif RS4** di staging: `charge_full` dan desain berbeda sekitar 10×, sehingga status
  `data terbatas`. Ada 22 zona suhu valid dan 7 nilai tidak valid. Pemeriksaan otomatis tanpa charger ditunda.
- **Simulasi biaya** pada satu inti kecil: 60 panggilan `evaluate()` dengan waktu maju dua detik per siklus,
  bypass aktif, charger dan sensor tiruan. CPU termasuk proses anak, PSS untuk shell penguji saja.
  Satu putaran: basis `850197e` 3 tick/1.337 KiB, draft `b69979e` 17 tick/1.379 KiB, revisi 5 tick/1.479 KiB.
  Pembacaan median memakai PID bridge, bukan empat proses anak seperti draft awal. Biaya RAM shell bertambah.
  Angka pendek ini sensitif terhadap penjadwalan dan bukan persen CPU selama pertandingan.
- Tidak ada daemon atau alarm baru. Ada pembacaan berkas tambahan pada siklus lama dan pemeriksaan
  `dumpsys` terbatas saat keluar game. Biaya seluruh pekerja, frame time, FPS dan deep sleep kandidat masih
  perlu diuji di perangkat setelah pemasangan disetujui.

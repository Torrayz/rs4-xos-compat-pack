# Fitur Smart RS4

Implementasi sepuluh fitur dari [issue #12](https://github.com/Torrayz/rs4-xos-compat-pack/issues/12).
Semua analisis berjalan lokal di WebUI saat halaman atau lembar dibuka, atau menumpang
pekerja yang sudah ada. Tidak ada daemon, alarm, jaringan, model ML, atau dependensi
runtime baru.

## Audit awal

Data yang sudah tersedia tanpa pembaca baru:

- Riwayat match `/data/adb/rs4-compat-history/<epoch>`: `M`, `P`, `H`, `S`, `D`, `T`.
- Monitor langsung: suhu baterai/papan/chip, arus, tegangan, RAM, ZRAM, penyimpanan.
- RS4 Doctor: kondisi sesaat, SIM, tidur, game, log diagnostik.
- Pekerja `bridge.sh` (poll 30 detik saat siaga), `focus.sh`/`turbo.sh`, `smart.sh`
  saat diminta, dan `monitor.sh`.

Kekurangan data yang ditemukan dan cara menutupnya:

| Fitur | Data kurang | Perubahan |
| --- | --- | --- |
| Adaptive Game Optimizer | Belum ada ringkasan setelan terukur | Analisis skor per setelan dari riwayat, satu saran di `advise()` |
| Smart Thermal Prediction | Titik suhu ada di `P`, belum dihitung tren | Tren suhu dan FPS linier dari titik `P`, `why[0]`, batas panas |
| Self-Healing Engine | Tidak ada yang memulihkan `focus.sh` mati | Cek murah di `bridge.sh` saat siaga, maks. 3 percobaan/pekerja/boot |
| Smart Frame Pacing | `H`/`worst` belum diringkas per fase | Patah per menit dan sebaran awal/tengah/akhir dari `H` |
| Smart App Optimizer | `S` hanya dibaca per match terakhir | Agregasi korelasi aplikasi latar dari maks. 15 match |
| Smart Network Advisor | `D` hanya menyimpan jenis jaringan | Tambah slot SIM opsional saat `net=data`; bandingkan sesi |
| Smart Charging Recovery | Tidak ada pembanding sebelum/sesudah cabut | Snapshot di `bridge.sh` pada sampel 30 detik yang ada |
| Smart Performance Score | Belum ada skor | Skor 0–100 dari FPS, waktu di bawah target, patah, panas, konsumsi |
| Smart Maintenance | `restTask` belum mensyaratkan dingin dan bukan game | Syarat suhu, layar mati, dicas, tanpa game/bypass, catat waktu |
| Smart Health Check | Belum ada ringkasan berkala | `smart.sh health`, dipicu `bridge.sh` saat siaga, maks. 12 lokal |

Risiko regresi dan penjagaannya:

- Format riwayat lama tetap terbaca; field baru hanya tambahan opsional ke-14 di `D`.
- Rekomendasi tetap satu jalur: `advise()` di WebUI. Fitur baru menambah data
  pendukung dan satu saran adaptif, bukan sistem saran kedua yang bertentangan.
- Tidak ada perubahan otomatis pada resolusi, profil panas, mode XArena, jaringan,
  sakelar bypass, proteksi baterai, atau setelan pengguna. Tombol saran tetap menunggu
  ketukan pengguna.
- Pengukuran saat main tidak bertambah: semua analisis web berjalan saat lembar
  atau halaman dibuka. Hook `bridge.sh` untuk Health Check, Self-Heal dan Maintenance
  hanya ada di cabang siaga; Charging Recovery hanya membaca beberapa berkas kecil
  dengan irama 30 detik yang sudah ada.

Perkiraan dan hasil ukur biaya runtime:

- Saat main: 0 proses baru, 0 alarm, 0 polling tambahan. `session_facts()` membaca
  satu baris `dumpsys -t 2 isub` sekali saat sesi berakhir, hanya jika jaringan data
  seluler dipakai; ID langganan tidak disimpan atau dicetak.
- Saat siaga: `bridge.sh` sudah bangun tiap 30 detik. Hook baru memakai beberapa
  pembacaan berkas kecil; Self-Heal dibatasi 3 percobaan per pekerja per boot dengan
  jeda 10 menit; Health Check memeriksa nama berkas ringkasan tiap 30 menit dan baru
  memulai `smart.sh` bila ringkasan terakhir sudah ≥7 hari.
- WebUI: perhitungan murni atas maksimal 30 baris riwayat, selesai dalam milidetik
  saat lembar atau tab dibuka.
- Penyimpanan: maksimal 12 berkas ringkasan kesehatan kecil di
  `/data/adb/rs4-compat-settings/health/`, berkas sementara di RAM
  `/dev/rs4-xarena-bypass/` (`charge_before`, `charge_recover`, `rest`, `heal`), dan
  format `D` bertambah paling banyak satu kolom.

## Implementasi

- **Adaptive Game Optimizer** — `adaptivePlan()` di `smart.js` membandingkan skala
  Android, batas panas dan penutup aplikasi latar dari match game dan target FPS yang
  sama. Butuh minimal 4 match dan 2 match per setelan; selisih skor minimal 6 atau
  waktu di bawah target minimal 8 poin. Saran tampil di Gaming dan ringkasan Game,
  dengan tombol yang baru berlaku setelah diketuk.
- **Smart Thermal Prediction** — `thermalForecast()` memakai tren suhu papan dari
  titik `P`, tren FPS pada rentang yang sama, `why[0]`, batas XOS/kernel dan match
  sebelumnya. Hasilnya perkiraan risiko, bukan ramalan sensor atau batas keamanan.
- **Self-Healing Engine** — `workerAlive()` memeriksa pid dan cmdline pekerja;
  `selfHeal()` di `bridge.sh` menjalankan ulang `focus.sh` atau `widget.sh` hanya
  saat layar mati, tanpa game, tanpa bypass dan di luar jeda. Widget hanya dipulihkan
  bila `widget.sum` ada. Dicatat di `$run/heal` dan log modul.
- **Smart Frame Pacing** — `framePacing()` membaca rentang `H` dan membagi patah
  (jeda ≥50 ms) ke awal, tengah dan akhir; menampilkan jumlah per menit dan vonis
  pendek di kartu match dan halaman Game.
- **Smart App Optimizer** — `appPatterns()` mengagregasi aplikasi latar yang tercatat
  sibuk saat patah dari maks. 15 match. Teksnya menyebut korelasi, belum sebab.
- **Smart Network Advisor** — `networkReport()` mengelompokkan sesi Wi-Fi, SIM 1 dan
  SIM 2 (slot dari field `D` opsional), lalu memisahkan ping rata-rata terendah dari
  lonjakan ≥150 ms paling jarang. Sesi data lama tanpa slot dihitung terpisah.
  Pemilihan jaringan tetap manual.
- **Smart Charging Recovery** — `chargeRecovery()` menyimpan snapshot 30 detik
  terakhir saat masih tercolok, menulis `charge_before` saat kabel lepas, dan
  membandingkan 30 detik setelah tersambung lagi. Laporan memuat arus baterai,
  tegangan, suhu, arus/tegangan adaptor, jeda, mode, kecepatan dan pembatasan panas;
  tampil di Kondisi, status, monitor Gaming dan ringkasan kesehatan. Tidak mengubah
  apa pun pada charger.
- **Smart Performance Score** — `matchScore()` memberi skor 0–100 (waktu di bawah
  target 45, 1% terendah 15, patah 15, tekanan panas 15, konsumsi 10), menyertakan
  dasar penilaian dan menandai data yang kurang.
- **Smart Maintenance** — `restTask()` hanya memanggil `appcode.sh auto` saat charger
  terhubung, layar mati, baterai <40 °C, tanpa game dan tanpa bypass, lalu mencatat
  waktu serta suhu di `$run/rest` (dibaca monitor Gaming sebagai `Pemeliharaan`).
- **Smart Health Check** — `smart.sh health` memeriksa baterai (satuan kapasitas dan
  siklus yang tidak konsisten ditandai belum terverifikasi), pengisian, RAM (PSI,
  ZRAM, ketersediaan, OOM, compaction), sensor termal dan keausan UFS. Ringkasan
  disimpan atomik dengan metadata sesi boot dan tren; maks. 12 ringkasan. Otomatis
  hanya saat siaga, dingin, dicas, layar mati, tanpa game/bypass, paling sering
  sekali per 7 hari. Tombol **Periksa sekarang** menjalankan pemeriksaan manual saat
  tidak main atau bypass aktif.

## Verifikasi

- `tests/smart.sh`: fixture lengkap baterai/pengisian/RAM/sensor/UFS, gating otomatis
  dan manual, data hilang ditandai `data terbatas`, siklus nol/turun belum
  terverifikasi, tren lintas boot, prune 12 ringkasan, `data_slot()`, `session_facts()`.
- `tests/bridge.sh`: suhu dan syarat pemeliharaan, Self-Heal (batas, jeda, widget
  terpasang/tidak, fokus habis tidak menghalangi widget), Health Check otomatis
  (gating, jeda 30 menit, ringkasan segar), Charging Recovery (jeda 30 detik, laporan
  penurunan arus/adaptor, jeda pengisian).
- `tests/turbo.sh`: field slot pada `session_facts()` untuk data, tidak untuk Wi-Fi
  atau helper yang tidak ada.
- `tests/ui.js`: halaman/tab Kesehatan, peringatan `Pemulihan cas`, `healthNow`,
  perbandingan jaringan, skor dan irama frame, panduan offline.
- `bash tests/run.sh`, `bash build.sh`, `git diff --check` dijalankan sebelum PR.
- Perangkat nyata (staged root, tanpa mengubah instalasi aktif): `health manual`
  membaca sensor asli dan menghasilkan ringkasan `data terbatas` karena
  `charge_full=4900000` / `charge_full_design=490000` ditandai beda sekitar 10×;
  22 zona suhu valid, 7 nilai tidak valid diabaikan; UFS `life_time_a=0x02`,
  `life_time_b=0x03`. `health auto` tidak menambah ringkasan saat layar menyala dan
  tidak dicas. `data_slot()` mengembalikan slot 1. Waktu 20× `health report` sekitar
  0,8 dtk total (~40 ms/panggilan termasuk start shell) dan 10× `health manual`
  sekitar 1,7 dtk total (~170 ms/panggilan) pada inti kecil dengan nice 15.

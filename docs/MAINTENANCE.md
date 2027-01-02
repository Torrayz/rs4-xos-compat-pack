# Peta perbaikan RS4

Mulai dari **Beranda → Layanan modul → Log diagnostik → Masalah**. Catat waktu dan tindakan terakhir,
lalu pilih **Semua** untuk melihat langkah pemulihannya. Jika dashboard gagal dibuka, tekan lama ikon
RS4 → **Log APK RS4**. [Cara membaca log](PANDUAN.md#log-diagnostik) · [Pengaman boot](PENYELAMATAN.md)

## Dari gejala ke kode

Jalur skrip di tabel relatif terhadap [`module/`](../module/). Nama tes relatif terhadap [`tests/`](../tests/).
Klik nama berkas untuk membuka sumber. Cari nama fungsi, bukan nomor baris yang mudah bergeser.

| Gejala | Bukti pertama | Fungsi atau komponen | Tes terdekat |
|---|---|---|---|
| Game tidak terdeteksi atau tetap dianggap aktif | Gaming, status mesin, `game` dan `pulse` | [engine.sh](../module/gaming/engine.sh) → `find_game`, `foreground`, `check`, `restore` | `games.sh` |
| Driver tidak tersimpan atau jejak GPU berbeda | `action.sh games`, pilihan tersimpan, proses game baru dan catatan Kontrol | [renderer.sh](../module/lib/renderer.sh) → `rd_policy`, `rd_observed`, `rd_commit`, `rd_restore`; [renderer.js](../module/webroot/ui/renderer.js) | `renderer.sh`, `driver-device.sh`, `driver-game.sh`, `ui.js` |
| XArena Performa dipilih, MLBB masih di mode lama | Thermal: peta saat boot, permintaan baca ulang, log APK, lalu mode **dan** profil TranUSF | [xos-game.sh](../module/xos-game.sh) → `xg_boot`; [mlbb.sh](../module/gaming/mlbb.sh) → `usf_snapshot`, `mlbb_sync`; [GameModeSync.java](../widget/src/local/rs4/widget/GameModeSync.java) | `xos.sh`, `turbo.sh` |
| Respons sentuhan berbeda setelah ganti mode | Sentuhan: mode, pilihan dan waktu bangun CPU | [engine.sh](../module/gaming/engine.sh) → `sync_panel`, `touch_profile`; [resources.sh](../module/gaming/resources.sh) → `latency_set` | `games.sh`, `turbo.sh` |
| FPS turun atau HP panas | Riwayat `G`, `T`, `F`, lalu trace pada detik yang sama | [turbo.sh](../module/turbo.sh) → `sync_limits`, `turbo_update`; [thermal.sh](../module/gaming/thermal.sh) → `heat_check`; [resources.sh](../module/gaming/resources.sh) → `gpu_floor` | `turbo.sh`, `cpu.sh` |
| Governor atau setelan tertinggal saat keluar | Gaming, Governor, `owned` dan `undo.*` | [focus.sh](../module/focus.sh) → `--guard`; [cpu.sh](../module/cpu.sh) → `cpu_restore`; [play.sh](../module/play.sh) → `play_restore` | `games.sh`, `cpu.sh`, `settings.sh` |
| Riwayat hilang, skor kosong atau saran aneh | Bandingkan ringkasan di disk, keluaran Gaming dan cakupan data | [history.sh](../module/gaming/history.sh) → `history_save`; [history.js](../module/webroot/ui/history.js) → `parseHistory`; [smart.js](../module/webroot/smart.js) → `matchScore`, `adaptivePlan` | `turbo.sh`, `ui.js` |
| Bypass tidak masuk atau tidak lepas | Bypass: pilihan manual, charger, bukti kepemilikan, hasil baca balik dan arus | [bypass.sh](../module/charging/bypass.sh) → `evaluate`, `engage`, `ours`, `release`, `guard` | `bridge.sh` |
| SmartPanel menyita CPU | Bypass: periksa sampel lanjutan dari PID yang sama | [panel.sh](../module/charging/panel.sh) → `panelCheck`; untuk add-on lihat [SmartPanel Lite](SMARTPANEL.md) | `bridge.sh`, [tes panel](BUILD.md#rs4-smartpanel-lite-tambahan-vector-opsional) |
| Pesan daya turun atau pemulihan cas | Bypass dan TranCharge, `charge_warn`, `charge_recover`, sampel sebelum dan sesudah sambung ulang | [recovery.sh](../module/charging/recovery.sh) → `chargeSample`, `chargeWindow`, `chargeCompare` | `bridge.sh` |
| Batas cas XOS atau NFC tidak tersedia | Status layanan, TranCharge, build ROM dan SELinux | [post-fs-data.sh](../module/post-fs-data.sh), [activate.sh](../module/activate.sh), [limit-init.sh](../module/limit-init.sh), [sepolicy.rule](../module/sepolicy.rule) | `action.sh status` di HP untuk layanan; `boot.sh` hanya menguji pengaman boot |
| Pekerja tidak pulih atau pekerjaan siaga ditunda | Bypass, Aplikasi, `heal`, `rest` dan `boot.try` | [idle.sh](../module/charging/idle.sh) → `idleSafe`, `healWorker`, `restTask`, `healthAuto`; [journal.sh](../module/journal.sh) → `rs_worker_pid` | `bridge.sh`, `apps.sh` |
| Health Check kosong atau data terbatas | RS4 Doctor → Kesehatan: sumber, waktu, sensor dan alasan | [check.sh](../module/health/check.sh) → `h_idle`, `health_check`, `h_status`; [power.sh](../module/health/power.sh), [system.sh](../module/health/system.sh), [store.sh](../module/health/store.sh) | `smart.sh`, `ui.js` |
| SIM, tidur atau RAM pekerja tidak sesuai | RS4 Doctor, jalur INTERNET terverifikasi, penghitung waktu layar mati, PSS | [smart.sh](../module/smart.sh) → `signal_report`, `rest_report`; [play.sh](../module/play.sh) → `internet_path`; [worker-memory.sh](../module/lib/worker-memory.sh) | `smart.sh` |
| Tombol dashboard, overlay atau widget gagal | Kontrol, Gaming, log WebUI dan APK pada waktu ketukan | [action.sh](../module/action.sh) → [control.sh](../module/control.sh) → `ct_set`, `ct_hud`, `ct_play`; [widget.sh](../module/widget.sh) → `wg_asked` | `settings.sh`, `hud.sh`, `card.sh`, `ui.js` |
| Log tidak lengkap | `events.missed`, respons APK dan filter WebUI | [journal.sh](../module/journal.sh) → `rs_write`, `rs_journal`; [diagnostics.js](../module/webroot/ui/diagnostics.js) → `renderLogs` | `journal.sh`, `ui.js` |
| Suara GVoice bermasalah | Pengubah suara, pemasangan model dan mode saat game aktif | [voice.sh](../module/voice.sh), [apply.sh](../module/apply.sh), [turbo.sh](../module/turbo.sh) → `voice_sync`, `voice_restore` | `turbo.sh` untuk mode, verifikasi audio di HP |
| Masalah setelah boot | Pengaman boot, Kernel, Kode Android | [bootguard.sh](../module/bootguard.sh) → `bg_early`, `bg_settled`; [pageowner.sh](../module/pageowner.sh), [bootimage.sh](../module/bootimage.sh) | `boot.sh`, `tracer.sh`, `engine.sh` |

### Contoh: FPS MLBB turun

1. Cari sesi berdasarkan jam mulai. Di `M`, FPS dan target adalah rata-rata seluruh sesi. Pakai `G` untuk
   menilai bagian dengan target puncak. Target lebih rendah juga bisa berarti lobi.
2. Cocokkan `T` (batas), `F` (cakupan histogram) dan `H` (rentang jeda) dengan `log/<waktu>`.
   [samples.sh](../module/gaming/samples.sh) membaca FPSGO dan histogram. [history.sh](../module/gaming/history.sh)
   menyimpan hasilnya. CPU dan GPU pada trace adalah beban **seluruh perangkat**, bukan biaya modul.
3. Bila data di disk benar tetapi hasil tampilan berbeda, ikuti `action.sh gaming` → `monitor.sh gaming` →
   `parseHistory()` → `matchScore()` atau `advise()`. Saran bisa sengaja ditahan saat kondisi tidak sebanding. Lihat
   [format riwayat](TEKNIS.md#riwayat-dan-saran-match) dan [syarat analisis](SMART.md).
4. Skor `/90` setelah cabut-pasang charger itu normal. Jika kosong, cocokkan `V` dan `D` lewat
   `powerMode()` dan cek `scoreDetail()`. Contoh data uji ada di [power.js](../tests/ui/power.js).

## Jalur eksekusi

- **Boot:** `post-fs-data.sh` → `bootguard.sh early` → kait XOS. `service.sh` memulai tugas satu kali
  dan pekerja. `boot-completed.sh` meminta `bootguard.sh settled` memverifikasi sistem stabil.
- **Gaming:** `focus.sh` memegang kunci, menjalankan pengaman dan menunggu kejadian.
  `gaming/engine.sh` menangani perubahan game dan mode; `turbo.sh`, `cpu.sh` dan `play.sh` menjalankan
  permintaan yang harus bisa dilepas. `lib/idle-apps.sh` juga dipakai `control.sh do clean`.
- **Pengisian:** `bridge.sh` memegang kunci dan satu siklus `evaluate()`. `charging/bypass.sh` mengurus
  permintaan driver; `panel.sh`, `recovery.sh` dan `idle.sh` ikut siklus yang sama. Sakelar manual
  tetap milik pengguna. Jangan melepas permintaan pihak lain atau mengubah sakelar untuk menyegarkan status.
- **Dashboard:** `webroot/index.html` menetapkan urutan. `app.js` menyediakan penghubung ke KernelSU,
  tema dan fungsi dasar. `ui/` berisi kontrol, diagnostik, Beranda, riwayat, gaming, perangkat, monitor
  dan navigasi. `smart.js` menganalisis data di halaman. `guide.js` berisi bantuan offline.
  Saat build, potongan `ui/` digabung ke `app.js` **di salinan ZIP saja**.
- **Android:** sumber overlay di [`hud/src`](../hud/src/local/rs4/hud/), APK RS4 di
  [`widget/src`](../widget/src/local/rs4/widget/), SmartPanel Lite di [`panel/src`](../panel/src/local/rs4/panel/).
  `stubs/` untuk kompilasi, `test/` untuk pengujian. Edit sumber, lalu bangun artefak lewat [BUILD.md](BUILD.md).
  Sumber modul kernel dan perangkat ujinya ada di [`kernel/pageowner/`](../kernel/pageowner/README.md).

## Data dan pemulihan

| Lokasi | Apa yang ada di sana |
|---|---|
| `/data/adb/modules/rs4_compat_pack/` | Paket aktif dan `files.sha256`. Cocokkan manifest dengan ZIP kandidat, bukan hanya nomor versi. |
| `/data/adb/rs4-compat-settings/` | Preferensi, `undo.*`, log `events`/`events.old`, ringkasan `health/` manual dan mingguan. |
| `/data/adb/rs4-compat-history/` | Maksimal 30 ringkasan dan 5 trace di `log/`. Nama berkas berupa detik epoch. |
| `/dev/rs4-ml-focus/`, `/dev/rs4-xarena-bypass/`, `/dev/rs4-widget/` | Status sementara, PID, kunci dan catatan pemulihan boot saat ini. |

Perintah diagnostik dari Termux tanpa mengubah setelan. `status` juga menyimpan hasil pemeriksaan
yang berlaku selama satu boot di `/dev/rs4-ml-focus/seen.*`.

```sh
su -M -c 'cd /data/adb/modules/rs4_compat_pack && /system/bin/sh ./action.sh status'
su -M -c 'cd /data/adb/modules/rs4_compat_pack && /system/bin/sh ./action.sh memory'
su -M -c 'cd /data/adb/modules/rs4_compat_pack && /system/bin/sh ./smart.sh health report'
```

`memory` menghitung setiap PID sekali pada pekerja terdekat yang terverifikasi. PSS APK terpisah dan
halaman di swap tidak masuk angka tersebut. Hindari menyimpulkan beban saat main dari satu pembacaan siaga.

## Saat mengubah kode

1. Mulai dari tes di tabel. Contoh: `/system/bin/sh tests/bridge.sh` di Termux tanpa root.
   File `module/{gaming,charging,health,lib}/` dimuat dengan `.` dari skrip induk. Tempatkan variabel
   sementara di `local`; hindari memuat ulang berkas atau memulai proses baru di setiap sampel.
2. Saat menambah kolom riwayat, uji pembaca lama, data rusak, `widget.sh` (`M/P/D`) dan WebUI bersama.
   Saat mengubah setelan, cek jalur masuk, keluar, gagal tulis, dan pemulihan setelah pekerja berhenti.
3. Jalankan `bash tests/run.sh`, `bash build.sh`, `git diff --check`. Pastikan Bun tersedia untuk uji
   WebUI. [Tes perangkat](BUILD.md#uji-di-hp-sungguhan) memakai HP siaga dan dijalankan terpisah.
4. Sebelum memasang kandidat, cadangkan paket aktif, setelan, riwayat dan checksum ke direktori unik
   di luar modul. Gunakan paket utuh beserta subfoldernya. Saat rollback kode, pertahankan data terbaru
   yang masih kompatibel. Jangan mengganti pekerja ketika game atau bypass aktif.

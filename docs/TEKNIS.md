# Catatan teknis

Untuk yang ingin tahu cara kerjanya, atau ingin memindahkan bagian tertentu ke HP lain. Semua angka diukur pada satu itel RS4
(`itel-S666LN`, MT6789, XOS 17 build `000470054`, kernel Aetherium 4.5) di bulan Desember 2026.

- [Susunan](#susunan) · [Mesin gaming](#mesin-gaming) · [Mode XArena](#mode-xarena) · [Panas](#panas)
- [Overlay](#overlay) · [Kunci panel](#kunci-panel-notifikasi) · [Anti salah sentuh](#anti-salah-sentuh) · [Resolusi](#resolusi-game) · [Saran match](#riwayat-dan-saran-match)
- [Bypass](#bypass-charging) · [Voice changer](#voice-changer) · [Layanan XOS](#nfc-trancharge-dan-batas-pengisian)
- [Kernel](#pelacak-ram-kernel) · [Boot image](#boot-dan-kode-android) · [Aplikasi](#aplikasi-siap-pakai) · [Widget](#widget) · [Pengaman boot](#pengaman-boot) · [WebUI](#webui)

## Susunan

Lihat [peta perbaikan](MAINTENANCE.md) untuk mencari gejala, sumber log, fungsi dan tes terkait.

| Berkas | Tugas |
| --- | --- |
| `focus.sh`, `gaming/engine.sh` | Siklus dan pengaman mesin gaming, deteksi game, mode XArena, pemulihan |
| `cpu.sh`, `turbo.sh`, `play.sh` | Governor, keputusan performa dan pengaturan selama game aktif |
| `gaming/thermal.sh`, `gaming/resources.sh`, `gaming/mlbb.sh` | Profil dan batas panas, PM QoS, RAM, GPU serta sinkronisasi TranUSF |
| `gaming/samples.sh`, `gaming/history.sh` | FPSGO, histogram, beban, konteks, pencatatan sesi dan riwayat |
| `xos-game.sh` | Pemetaan MLBB ke profil Performa bawaan XOS saat boot, pemeriksaan aturan TranUSF sesuai permintaan |
| `bridge.sh`, `charging/` | Siklus bypass dan pengaman, SmartPanel, pemulihan cas, pekerjaan saat siaga |
| `hud.dex` | Overlay. Sumbernya di `hud/src` |
| `widget.sh`, `widget.apk` | Widget beranda dan penerima privat untuk sinkronisasi MLBB. Sumber aplikasinya di `widget/` |
| `journal.sh` | Catatan kejadian modul dan pengambilan log privat APK saat diminta |
| `smart.sh`, `health/` | Asisten RS4: SIM, tidur dan game saat diminta; kesehatan manual atau mingguan saat siaga |
| `control.sh`, `action.sh`, `monitor.sh` | Yang dipanggil WebUI dan tombol overlay |
| `lib/` | Pemilihan aplikasi menganggur dan pengukuran RAM pekerja saat diminta |
| `bootguard.sh` | Pengaman boot |
| `activate.sh`, `map.sh`, `tabs.sh`, `limit-init.sh`, `*.policy` | TranCharge dan batas pengisian |
| `voice.sh`, `apply.sh` | Model suara GVoice |
| `pageowner.sh`, `bootimage.sh`, `appcode.sh` | Kernel, boot image, dan kompilasi aplikasi |

Dua proses shell menetap, `focus.sh` dan `bridge.sh`, masing-masing dengan penjaga yang mengembalikan semuanya kalau
prosesnya mati. Keduanya di inti kecil dengan nice 5. `widget.sh` hanya ikut berjalan kalau widgetnya dipasang. Keadaan sementara ada di `/dev/rs4-ml-focus` dan
`/dev/rs4-xarena-bypass`, setelan di `/data/adb/rs4-compat-settings`, dan riwayat di `/data/adb/rs4-compat-history`.

**Aturan yang dipegang semua bagian:** catat dulu nilai lama, baru ubah, lalu baca balik. Nilai yang sudah diganti pihak lain
tidak ditimpa saat mengembalikan. Yang diingat Android setelah reboot (jangan ganggu, hemat data) dicatat di penyimpanan
sebagai `undo.*`, jadi tetap dikembalikan walau HP mati mendadak di tengah game.

## Mesin gaming

Tiap 5 detik saat layar menyala, `focus.sh` membaca daftar permukaan yang sedang digambar dari
`/sys/kernel/fpsgo/common/render_info`. Itu hanya beberapa pembacaan berkas. Android baru ditanya sekali untuk aplikasi yang
belum pernah dilihat: apakah aktif di XArena (`game_space_*`), atau dinyatakan sebagai game oleh pembuatnya
(`cmd game list-modes`). Jawabannya disimpan sampai setelan berubah.

Untuk game yang dikenali, tiap detik diperiksa apakah masih di depan. Thread yang dibantu:

| Mesin | Thread |
| --- | --- |
| Semua | Thread yang menyerahkan frame menurut FPSGO, dan thread layar serta sentuhan |
| Unity | `UnityMain` yang paling sibuk, `UnityChoreographer` |
| Unreal, Godot, SDL | `GameThread`, `GodotMain`, `SDLThread`, ditambah `RenderThread`, `RHIThread`, `GLThread`, `VkThread` |
| Tidak dikenal | Tiga thread tersibuk yang memakai minimal 15% satu inti, dinilai setelah 5 detik lalu tiap menit |

Prioritas dicatat bersama waktu lahir thread-nya, jadi nomor thread yang dipakai ulang tidak ikut berubah saat dikembalikan.
Kalau permukaan gambarnya berganti, misalnya setelah video, sesi tetap berlanjut dan thread dipilih ulang.

## Mode XArena

`transsion_game_function_mode` dibaca saat game tampil, saat setelan berubah, dan tiap 20 detik.

| Mode | CPU | Profil MediaTek | Latensi bangun CPU | Lainnya |
| --- | --- | --- | --- | --- |
| Hemat Daya | Governor harian | Bawaan | Bawaan | |
| Seimbang | Governor harian | `rs4_lite` | maks. 1050 µs | |
| Performa | `performance` saat dibutuhkan | `rs4_game` | maks. 150 µs | Aplikasi latar dibatasi ke inti 0–1 |

- Game yang tidak ada di XArena memakai mode terakhir. Game yang ada di XArena mengikuti XArena sepenuhnya, juga saat
  XArena dimatikan.
- `performance` hanya diambil dari `sugov_ext` atau `schedutil` dengan parameter standar, dan tidak melebihi frekuensi pabrik.
- **Cadangan RAM**: `watermark_scale_factor` dinaikkan ke 200 selama main. ROM memakai 10, dan vendor sendiri memakai 200
  untuk beberapa game saja.
- **Batas bawah GPU** 857 MHz hanya diminta saat FPS di bawah 90% target dan GPU minimal 92% sibuk di bawah 850 MHz. GPU
  yang penuh di frekuensi rendah tetapi mencapai target dibiarkan: 118,50 dengan dan 118,52 FPS tanpa batas bawah.

### Respons sentuhan

Tabel mode di atas berlaku untuk **Otomatis**. `control.sh set touch auto|light|quick|max` menyimpan satu preferensi
di `rs4-compat-settings/touch`. `focus.sh` membacanya bersama mode XArena. Pilihan yang rusak kembali ke Otomatis.

| Profil | Looper UI game (dari nice −10) | UnityChoreographer | PM QoS |
| --- | ---: | ---: | ---: |
| Ringan | tetap | −4 | 1050 µs |
| Cepat | −11 | −8 | 350 µs |
| Maks | −12 | −10 | 150 µs |

Hanya thread biasa milik game yang memenuhi syarat yang dinaikkan. Thread render dan loop mesin tetap memakai aturan
semula. Penggantian tingkat memakai jurnal pemulihan yang sama. Saat gambar berhenti, panel notifikasi dibuka, layar
mati, atau game ditinggalkan, permintaan `/dev/cpu_dma_latency` dilepas. Kernel juga melepasnya saat proses berakhir.
Jika akses gagal, pekerja mencatatnya sekali dan mencoba lagi pada sesi berikutnya.

Nilai di atas adalah batas yang diminta untuk keluar dari keadaan idle CPU. Sistem menggabungkan semua permintaan dan
memakai yang paling ketat. Di RS4 ini ketiganya terbaca kembali saat tidak ada permintaan lain yang lebih ketat.
Ini bukan pengukuran jeda sentuh. Sakelar report rate generik tidak diteruskan ke FT8057S.

## Panas

`rs4_game.conf` dan `rs4_lite.conf` dibuat dari profil game vendor lewat `tools/thermal-profile.js`, dan dipasang lewat klien
vendor `thermal_intf`.

- Dibandingkan `thermal_policy_08.conf`, berubah `min_target_tj`, `trip_tpcb`, `target_tpcb` dan ambang SKIN
  pada `thermalhal-threshold`. Target maksimum chip 85 °C, tabel pengisian dan trip kritis kernel tetap.
  Ini nilai konfigurasi, bukan hasil pengukuran chip atau jaminan seluruh permintaan diterapkan.

| Profil | Target chip min–maks °C | Intervensi → target papan °C | SKIN berat/kritis/darurat/mati °C |
| --- | --- | --- | --- |
| Vendor 08 | 60–85 | 48 → 51 | 52/56/58/80 |
| Lite | 70–85 | 50 → 54 | 54/56/58/80 |
| Performa | 85–85 | 58 → 62 | 58/60/64/80 |

- Performa mundur ke lite di papan 58 °C atau baterai 48 °C, dan ke batas vendor di 61 °C atau 50 °C. Seimbang mundur di
  55 °C atau 46 °C. Sensor yang tidak terbaca dianggap panas.
- Tanpa proteksi bawaan yang bisa diverifikasi, pelonggaran tidak dipakai sama sekali.
- `focus.sh` memakai `inotifyd` yang sudah ada. Saat merender di Seimbang/Performa, `turbo.sh` membaca global
  `tran_high_temperature_limit_refresh_rate` saat mulai/lanjut, perubahan setelan global atau target tinggi turun
  ke ≤60, dan sebagai cadangan tiap 20 detik (5 detik saat pembatas aktif atau tidak terbaca).
- `sync_limits()` menahan permintaan `performance` dan batas bawah GPU jika XOS meminta pembatasan layar,
  nilai XOS tak terbaca, atau `is_cpu_limit`/`is_gpu_limit` aktif. Pengaman suhu lokal juga melepas keduanya.
  Selama penahanan eksternal, RS4 tidak meminta ulang profil longgar; jika pengaman lokal ikut aktif, profil
  dikembalikan ke vendor. Pergantian sinyal layar sendiri tidak menulis profil. Jika PowerHAL mengambil alih
  dengan profil vendor dua kali dalam 30 detik, kontrol profil dilepas sampai game ditinggalkan.
- `hold` berakhir setelah minimal 5 detik tanpa sinyal batas, dengan pembacaan XOS 0 yang baru. Dalam `adapt`,
  governor harian dipertahankan selama game masih mencapai ≥97% target. Penurunan target ≥90 → ≤60 bersamaan
  dengan `dfps_ceiling` ≤60 bisa memicu `adapt` tanpa dianggap panas. FPSGO dibaca per thread setiap 5 detik.
  Bantuan tersedia lagi pada sampel pertama yang kurang. Tidak ada penulisan target FPS atau refresh rate.
- Saat charger online, gate 0 dan arus baterai >100 mA, tiga sampel dekat target di Performa memberi kesempatan
  governor harian bekerja (`charge`). Setelah keluar dari penghematan ini, tunggu minimal 30 detik sebelum
  menghitung tiga sampel lagi. Bypass, batas arus dan ambang panas pengisian tidak ditulis oleh jalur ini.
- Ketika sinyal XOS mulai aktif atau target tinggi jatuh, `cmd display get-active-mode 0` dan status thermal
  `com.transsion.usf/.UsfMainService` dibaca sesaat, paling sering sekali per 15 detik. Ada satu cek susulan bila
  batas XOS bertahan. Nama aplikasi lain tidak dicatat. Ini sampel keadaan setelah kejadian, bukan bukti urutan
  sebab-akibat. Tidak ada pembaca logcat, pengamat baru atau pengambilan data tambahan ketika game siaga.

### Profil XOS untuk MLBB

Pada ROM port ini, `TranThermalEngine.findMatchingConfig()` mencari kecocokan paket di `scene_list`
sebelum `getGameModeTempConfig()`. `com.mobile.legends` langsung cocok dengan `scene_game`, sehingga
memilih Performa di XArena saja belum memilih `scene_game_performance_mode` di TranUSF.

`action.sh mlbb on|off` menyimpan pilihan terpisah dari profil MediaTek. Bawaannya mati. Saat diaktifkan,
`post-fs-data.sh` memanggil `xos-game.sh` sebelum Android memulai TranUSF. Pilihan dibaca dengan `read`
karena BusyBox ash KernelSU mengembalikan teks kosong untuk `$(<file)`. Jika pemetaan gagal, penanda
`skipped` ditulis sebelum `/system/bin/sh` mencatat peringatan lewat fungsi jurnal mksh. Untuk satu paket tersebut, entri
langsung diganti dua rute `package_list`: `performance_mode` (mode fungsi 2) ke `scene_game_performance_mode`,
`common` ke `scene_game`. `fps="common"` berlaku untuk semua target. Pemilihan berdasarkan mode fungsi yang
dibaca TranUSF, yang bisa tertinggal dari tampilan XArena. Pindah aplikasi dan layar mati tetap ditangani XOS.

| Aturan ROM | Permintaan batas CPU pertama | Permintaan batas layar pertama |
| --- | --- | --- |
| `scene_game` | Level 20 di papan 46 °C, lalu 21/22 di 50/52 °C | 52 °C |
| `scene_game_performance_mode` | Level 9 di papan 54 °C | 54 °C |

Angka level CPU adalah kode, bukan persen. Profil Performa menunda intervensi tetapi pada 54 °C tabel
meminta 60% pada dua klaster. Tabel suhu, CPU, pengisian dan aturan aplikasi lain tidak ditulis ulang.
Ini perilaku konfigurasi ROM, bukan hasil pertandingan. Ada jalur pembatas lain, termasuk kernel dan HAL.

Sumber `/tr_product/etc/vconfig/thermal/tran_thermal.xml` dan `Usf.apk` harus cocok dengan SHA-256 yang
diuji. Hasil juga diverifikasi sebelum dan sesudah bind satu berkas dari tmpfs hanya-baca (sekitar 68 KiB
isi, kapasitas 128 KiB). Lewati jika boot sebelumnya gagal, berkas sudah dilapisi, atau konfigurasi berbeda.
Perubahan hilang saat restart dan hanya dibuat kembali jika pilihan masih aktif. Tidak ada penulisan ke
partisi ROM, pemuatan ulang paksa, atau proses pemantau tambahan.

Bedakan pilihan **tersimpan**, berkas **disiapkan**, aturan **dimuat** dan profil **terpilih saat main**.
`Mesin gaming` membaca `thermal_engine config` saat diminta, memeriksa kedua rute dan ambang layar.
Saat pemetaan disiapkan, `turbo.sh` memanggil `usf_snapshot()` di `gaming/mlbb.sh` untuk membaca
`thermal_engine state` sekitar lima detik setelah masuk MLBB di Seimbang/Performa. Pemeriksaan berbagi
jeda 15 detik dengan pencatatan saat batas berubah.
Catatan berisi nama aturan dan kecocokan game, bukan nama aplikasi lain.

**Sinkronisasi setelah reboot ([#11](https://github.com/Torrayz/rs4-xos-compat-pack/issues/11)).**
Pada build ini, `TranThermalEngine` mulai dengan mode fungsi 0. Pengamat `Settings.Secure` milik
`TranSystemStateManager` bisa membaca ulang `transsion_game_function_mode` dan mengirimkannya ke mesin
termal. Jalur otomatis berhasil memilih profil Performa saat MLBB pertama kali dibuka pada
[satu dari dua boot yang direncanakan](#uji-sinkronisasi-mlbb).

1. Hanya saat sampel masuk menunjukkan `scene_game`, fungsi 0, game aktif, MLBB tepat di depan,
   `multi=false` dan tidak ada permintaan batas layar. Periksa penanda pemetaan, pilihan modul, daftar
   XArena, pembatasan kernel, suhu, serta baca ulang status XArena dan mode pengguna (1 atau 2).
2. Bila APK RS4 1.2.3 terpasang, pekerja memeriksa lagi catatan sesi, PID serta `/top-app` lalu mengirim
   broadcast eksplisit ke `local.rs4.widget/.GameModeSync` untuk pengguna 0. Permintaan asinkron ini
   dibatasi empat detik. Penerima privat menolak permintaan lama berdasarkan waktu sejak boot, XArena
   yang sudah tidak aktif atau pilihan yang berubah. Ia memanggil `ContentResolver.notifyChange` pada
   URI Secure tetap, flag 0. Pengamat membaca nilai terkini. Tidak ada penulisan mode, sinkronisasi
   jaringan, tampilan, izin tambahan atau layanan baru. Tanpa APK, modul mencatat keterbatasan itu.
3. Satu sampel susulan memeriksa mode **dan** profil. Pengiriman notifikasi saja tidak dianggap berhasil.
   Tidak ada percobaan berulang dari sampel susulan atau saat batas berubah. Jika game ditinggalkan
   lalu segera dibuka lagi, permintaan berikutnya berjarak minimal 180 detik di pekerja yang sama.

### Uji sinkronisasi MLBB

Perangkat RS4 `000470054`, 1 Januari 2027, Performa tersimpan, tanpa pergantian mode manual.
Angka 52/54 °C adalah ambang pembatasan layar berdasarkan suhu papan.

**Sebelum reboot berikutnya.** Keempat sesi ini berlangsung pada boot yang sama. APK 1.2.3
dipasang saat siaga setelah dua pembukaan pertama.

| Pembukaan | Hasil |
|---|---|
| 12.04 WIB, `c770feb`, tanpa kabel, 60 detik | `scene_game`, fungsi 0. Android menolak notifikasi dari `app_process` mandiri (`SecurityException: Failed to find PID`). |
| 12.12 WIB, versi sama, dengan kabel, 48 detik | Tetap fungsi 0 pada lima pembacaan. Membuka dua kali saja belum cukup. Error yang sama pada proses pembantu. |
| 12.18 WIB, APK 1.2.3, dengan kabel, 90 detik | Detik 10 masih 0. Modul dan APK mencatat satu permintaan pada 12.18.30. Detik 18 sudah 2 dan `scene_game_performance_mode`, bertahan sampai detik 90. Sampel susulan modul: `depan=game`, `multi=false`, 120 Hz. |
| 12.23 WIB, APK sama, dengan kabel, 48 detik | Lebih dari 180 detik sejak permintaan. Kelima pembacaan langsung menunjukkan fungsi 2 dan profil Performa. Tidak ada permintaan baru di log modul maupun APK. Bypass lepas, arus +5,00 A setelah keluar. |

Sesi `1798780705`: 113,4/118,0 FPS termasuk pemuatan (15 sampel), 119,8/120,0 pada 12 sampel
mulai detik 27 trace. Dua frame ≥50 ms dari 6.433 frame terukur. Papan/baterai maksimal 45/39 °C,
tidak ada pembatas kernel/XOS dalam 82 pemeriksaan. Bypass terverifikasi `gate=1`, baterai 28%,
lalu `gate=0` dan arus +5,10 A sekitar 20 detik sesudah keluar. Governor kembali `schedutil` dan
profil MediaTek `thermal.conf`. Sesi ini membuktikan pemulihan saat MLBB sudah terbuka.

SmartPanel pada sesi ini memakai sekitar 2,52% satu inti sejak peluncuran (228 tick dalam 90,31 detik).
Pada jendela `gate=1` dari detik 26 hingga 90, kenaikannya hanya 3 tick dalam 63,75 detik, sekitar
0,05% satu inti. PSS SmartPanel 68–70 MiB pada dua pembacaan. Ini angka seluruh proses, bukan biaya
Lite atau APK RS4. Jeda log dari permintaan modul hingga balasan APK 127 ms adalah waktu berlalu,
bukan waktu CPU.

**Pembukaan pertama setelah reboot: [uji 1/2 lulus](https://github.com/Torrayz/rs4-xos-compat-pack/issues/11#issuecomment-8274286100).**
Pada 12.47.49 WIB (sesi `1798782478`, `13cf191`), MLBB dibuka selama 75 detik dengan kabel.
XArena menyimpan Performa (2), tetapi pada detik 11 TranUSF masih membaca fungsi 0 dan `scene_game`.
Log modul dan APK mencatat satu permintaan. Dari detik 18 hingga 75 semua sampel menunjukkan fungsi 2
dan `scene_game_performance_mode`. Pemeriksaan susulan mengonfirmasi `depan=game`, `multi=false` dan
layar 120 Hz. MLBB tetap terbuka selama perpindahan.

- FPS rata-rata 116,2/120 termasuk pemuatan (11 sampel), 119,9/120 mulai detik 25 trace (9 sampel).
  Histogram detik 30–69: 0 dari 4.450 frame ≥50 ms. Ini uji masuk game, bukan pertandingan.
- Puncak papan/baterai 46/41 °C. Tidak ada pembatas kernel atau XOS dalam 63 pemeriksaan.
  Saat bypass aktif, SmartPanel memakai sekitar 0,09% satu inti (6 tick dalam 64,84 detik).
  PSS seluruh proses SmartPanel 70–71 MiB pada dua pembacaan.
- Baterai tetap 66% selama bypass terverifikasi. Setelah keluar, `gate=0` dan arus baterai kembali
  +4,93 A sekitar 20 detik kemudian. Kedua governor kembali `schedutil`, profil MediaTek `thermal.conf`.

Ulangi pembukaan pertama pada boot berikutnya untuk verifikasi kedua. Uji mode lain mengikuti
[panduan pengujian perangkat](BUILD.md#uji-di-hp-sungguhan).

## Overlay

`hud.dex` dijalankan `app_process` sebagai root hanya selama game tampil. Tidak ada APK, jendela, atau konteks GPU. Ia
menggambar satu layer SurfaceFlinger dengan CPU, lalu perangkat keras layar menumpuknya di atas game. Android 17 menolak
WindowManager untuk proses seperti ini.

- **FPS** dari tabel FPSGO kernel. **Suhu, CPU, GPU, RAM, daya** dari berkas kernel yang tetap terbuka.
- **Ping** dari `NETLINK_SOCK_DIAG`: RTT yang sudah diukur kernel untuk koneksi TCP milik UID game. Dipilih koneksi yang
  paling baru aktif dan bukan port web. Tidak ada paket yang dikirim. Dibandingkan dengan `ss`: 57 dan 57,0 ms, 45 dan
  45,2 ms. Biayanya 1,4 ms CPU tiap 5 detik.
- **Sisa waktu** dari `charge_counter` dibagi rata-rata arus tiga menit terakhir, dikurangi 2%.
- **Pengukuran lama**, 20 detik per keadaan di layar uji: versi mini 0,85% satu inti kecil (v3.1: 0,90%), halaman FPS 1,35%,
  Kondisi 1,15%, Alat 0,90% (panel v3.1: 1,30%). Sensor yang tidak sedang ditampilkan tidak dibaca. RAM 41 MB, 23 MB di
  antaranya salinan boot image yang tidak bisa dibagi oleh proses mandiri. Pengaruhnya ke FPS di dalam game belum diukur.
- **Mode XArena** hanya ditampilkan, dari berkas yang ditulis mesin gaming begitu modenya berganti. Tombol yang juga ada di
  XArena sengaja tidak dipasang di sini, lihat [XARENA.md](XARENA.md).
- Sentuhan lewat saluran InputDispatcher sendiri yang ditandai tepercaya, jadi game tidak menganggap layarnya tertutup.

### Tombol saat main

**Alat**, **Tampil** dan **Mini** memakai layer panel yang sama. Gambar diperbarui saat halaman,
setelan, jawaban tombol, orientasi atau mode terkait berubah. Grafik dan Kondisi tetap mengikuti
interval sensor. Selama memilih info mini, pembuatan ulang kapsul ditunda sampai panel ditutup.
Jumlah info tambahan dibatasi empat dan urutannya mengikuti ketukan.

`control.sh play` membaca jaringan dan pilihan sentuhan saat membuka Alat. Perubahan tampilan hanya
membaca kembali berkas lokal. Penulisan diserialkan dengan `flock` singkat agar pilihan WebUI dan
overlay tidak saling menimpa. Untuk jaringan dan sentuhan, HUD harus terdaftar dan PID harus cocok
dengan game di depan yang dicatat pekerja. Ketukan pada koneksi yang sudah berganti memperbarui
status tanpa mengubah jaringan. Respons sentuhan hanya bisa dipilih saat `last_mode` Seimbang atau Performa.
Pekerja mengikuti preferensi `touch` pada siklus render biasa. Kontrol ini tidak tersedia di demo.

**Uji terisolasi, 1 Januari 2027.** APK game tidak dijalankan. Ketukan di layar virtual 806 × 360
memakai `hud.dex` modul, `control.sh` dan berkas uji terpisah. Lulus: jumlah usapan, sentuhan,
kepekatan, interval, peringatan, pilihan rekaman, isi mini, kembali ke mini dan ubah ukuran.
Uji bitmap kiri/kanan memeriksa juga mode Hemat, penghemat data milik pengguna dan batas empat info.

Perbandingan terpisah pada layar virtual yang sama: ukuran 85%, interval 1 detik, CPU/GPU/suhu chip,
sekitar 10 detik per keadaan. CPU proses HUD dari selisih tick pengguna + sistem, 100 tick/detik.
PSS adalah memori seluruh proses HUD pada akhir tiap jendela, bukan biaya tombol saja.

| Keadaan | CPU satu inti sebelum → sesudah | PSS sebelum → sesudah |
|---|---:|---:|
| Mini | 0,80% → 0,70% | 57,8 → 57,3 MiB |
| Alat terbuka | 0,99% → 0,50% | 59,2 → 58,8 MiB |

Dari membuka grafik lalu pindah ke Alat, panggilan skrip kontrol berkurang dari dua menjadi satu.
Tidak ada pekerja menetap atau timer baru. Sampel pendek, satu tick setara sekitar 0,1 poin CPU.
Belum mengukur dampak saat pertandingan, komposisi layar, layanan Android atau biaya sesaat per ketukan.

## Kunci panel notifikasi

Android punya tanda resmi untuk ini: `cmd statusbar send-disable-flag statusbar-expansion`. `system_server` memegangnya untuk
shell sampai dilepas atau HP dinyalakan ulang.

- Yang memasang hanya overlay, setelah ia siap menghitung usapan. Kalau overlay mati, mesin gaming melepas kuncinya paling
  lambat 20 detik.
- Usapan dilihat oleh layer tanpa gambar setinggi 30 dp di tepi atas dengan `InputConfig.SPY`. Layer seperti ini menerima
  salinan sentuhan, dan game tetap menerima aslinya.
- `SPY` tanpa `TRUSTED_OVERLAY` membuat `InputDispatcher` menghentikan seluruh sistem. Karena itu kedua tanda selalu dikirim
  bersamaan, dan angkanya dicocokkan dengan `android.os.InputConfig` milik HP. Kalau berbeda, kunci panel tidak dipakai.
- Panel dibuka 120 ms setelah jari terangkat. Sistem mengikuti usapan yang sama, dan di HP ini panel yang dibuka selagi jari
  masih menempel pernah tidak jadi terbuka. Kalau setelah 0,6 detik panelnya belum tampil, permintaannya diulang sekali.
- Selama panel terbuka, kunci tidak dipasang, karena memasangnya akan menutup panel. XOS memindahkan game dari grup
  `top-app` ke `foreground`, tetapi statusnya tetap `TOP`, jadi sesi dan overlay dipertahankan. CPU sementara kembali biasa.
- Diuji di layar asli dengan usapan 100, 200, 350 dan 600 ms di sisi kiri serta 150 ms di sisi kanan: 5 dari 5 terbuka, dan
  terkunci lagi 766 sampai 1.504 ms setelah ditutup. Di atas layar kunci XOS menjeda gamenya, jadi di sana sesinya terputus
  dan tersambung lagi setelah sekitar 4 detik.
- Memasang dan melepas bisa terjadi bersamaan saat game ditutup. Setelah memasang, catatan dan status game diperiksa lagi,
  dan mesin gaming melepas sekali lagi setelah game dinyatakan selesai. Kedua urutan diuji di `tests/settings.sh`.

## Anti salah sentuh

Chip sentuh FocalTech FT8057S punya register `0x8C` yang memilih sepasang sisi tempat telapak diabaikan: 0 untuk posisi tegak,
1 dan 2 untuk kedua posisi mendatar. Drivernya menerima rotasi layar Android (`0`, `1`, `3`) lewat `/proc/tp_rotate`.

- Di ROM ini tidak ada yang menulis ke berkas itu. Dicari di framework, layanan, HAL, dan berkas init. Nilainya terbaca 0
  juga saat game mendatar.
- Overlay sudah tahu rotasi layar dari pembacaan layar tiap detik, jadi ia yang menulis, hanya saat arahnya berubah.
- Kalau overlay mati mendadak, mesin gaming mengembalikannya ke 0 paling lambat 20 detik, dan selalu saat game ditutup.
- "Pencegahan Salah Sentuh" milik XArena menulis daftar area ke `/proc/custom_mistouch`. Lapisan umum drivernya meneruskan
  itu sebagai perintah `0x6c`, sedangkan fungsi penerima di driver FT8057S hanya mengenal `0x64` sampai `0x67`. Perintahnya
  dibuang tanpa pesan. Mode game untuk layar sentuh (`0x68`) bernasib sama.
- Layar RS4 dengan chip Omnivision TD4160 tidak punya berkas ini, jadi sakelarnya disembunyikan.

## Resolusi game

`cmd game set --downscale` adalah intervensi per paket milik Android. Layar tidak diubah: `wm size` tetap 720x1612. Untuk paket
yang tidak berkategori game Android menjawab `is not of game type`. `control.sh` memeriksa hal yang sama lebih dulu.
`list-modes` memilih profil yang dicari di `list-configs`. Standar tidak memakai skala dari mode 4 (Khusus).
Angka 0 dalam catatan berarti tidak terbaca. Setelah perubahan terkonfirmasi, `scaled` dan `scale.<paket>` menyimpan
profil dan skala sebelumnya. Saat mencopot modul, hanya pulihkan jika profil dan skala masih cocok dengan milik RS4.

## Renderer per game

Ikon RS4 membuka WebUI modul. `ui/renderer.js` menggunakan jawaban `games` yang sudah diminta tab Gaming.
`lib/renderer.sh` membaca dua daftar `Settings.Global` saat membaca XArena: `angle_gl_driver_selection_pkgs`
dan `angle_gl_driver_selection_values`. Android mencari nama paket lalu memakai nilai pada indeks yang sama.
`native` meminta GLES Mali, `angle` meminta ANGLE dan `default` atau entri yang tidak ada mengikuti Android.
Pilihan ini berlaku saat proses baru disiapkan. API Vulkan asli tetap ditentukan game.

- `rd_policy` memeriksa driver sistem, pustaka ANGLE, status game, paksaan global dan `angle_egl_features`
  (daftar ketiga yang terikat indeks). Daftar rusak atau ganda ditolak. Dukungan ANGLE yang tidak terkonfirmasi
  menonaktifkan pilihan itu. `rd_observed` membaca `dumpsys gpu --gpustats` sekali saat halaman dimuat
  di luar sesi game.
  Jejak didasarkan pada `angleInUse`, `createdGlesContext` dan `createdVulkanSwapchain`. Membuat perangkat
  Vulkan saja belum membuktikan adanya gambar. Statistik per paket bukan identitas renderer satu match.
- `control.sh renderer PAKET PILIHAN SEBELUM` memeriksa instalasi dan kategori game, lalu memeriksa pilihan lama
  di bawah kunci khusus penulisan driver. `rd_commit` memeriksa kedua daftar sebelum dan sesudah perubahan. Android menyediakan
  dua kunci terpisah, bukan satu transaksi. Jika penulisan gagal, `rd_rollback` mencoba mengembalikan pasangan
  yang masih cocok dengan langkahnya. Konflik dilaporkan, bukan ditimpa. RS4 tidak menulis pilihan global semua aplikasi.
- `renderer.<paket>.pref` mencatat nilai awal, nilai terakhir dan detik perubahan; `absent` berarti tanpa entri.
  Saat dicopot, tugas pemulihan yang sudah ada membaca ulang daftar dan hanya memulihkan entri yang masih cocok.
  `turbo_begin` membandingkan penanda lokal saat kembali ke game. Tidak ada pemeriksaan driver pada siklus frame.

## Riwayat dan saran match

`gaming/history.sh` menyimpan satu berkas per sesi, 30 sesi terakhir. Kembali ke game yang sama dalam 3 menit
melanjutkan sesi, kecuali resolusinya berbeda atau renderer diganti lewat RS4. WebUI membacanya lewat `webroot/ui/history.js`.

| Baris | Isi |
| --- | --- |
| `M` | Waktu, paket, mode terakhir, menit, FPS dan target rata-rata, % sampel <90% target, puncak suhu, lima penghitung, 1% terendah, patah, GPU |
| `P` | Maksimal 60 titik grafik: rata-rata FPS, minimum FPS, puncak suhu papan per kelompok |
| `H` | Rentang waktu yang berisi frame 50 ms atau lebih |
| `S` | Konteks saat patah: RAM, penyimpanan, aplikasi latar, lainnya; nama paket teratas bila dapat dipastikan |
| `D` | Skala Android, jaringan, baterai awal dan akhir, % sampel terhubung charger, mA rata-rata saat baterai memasok daya tanpa charger, pilihan panas dan aplikasi latar, RTT TCP P50/P90 dan jumlah sampel, profil Android, slot SIM opsional |
| `T` | Jumlah siklus render, siklus dengan batas kernel, permintaan layar XOS, XOS tidak terbaca, transisi target ≥90 → ≤60, target puncak |
| `V` | Versi 1, setelan berubah, sentuhan, konteks TranUSF, jalur jaringan, sampel daya, tercolok, pengurasan, jeda, daya tidak pasti, siklus kernel tidak terbaca |
| `F` | Versi 1, detik tercakup, jumlah frame, jeda ≥100 ms, frame lebih dari dua interval target puncak |
| `G` | Versi 1, semua sampel FPS, lalu saat target puncak: jumlah, FPS rendah, FPS rata-rata, permintaan XOS, keduanya bersamaan |
| `A` | Versi 1, jumlah jeda terkait UID teratas dan jumlah rentang terkait dengan FPS rendah |

`T` merangkum keadaan terakhir yang diketahui setiap siklus. Persentase XOS dan kernel memakai jumlah sampel
terbaca masing-masing (kernel mulai `V`). `V/F/G/A` opsional; pembaca lama dapat melewatinya.
Riwayat lama tanpa `T` tetap bisa dibaca. Di trace rinci, setelah MHz GPU ada `dfps_ceiling` (0 bila tidak tersedia),
penanda XOS (`0`, `1`, `?`), batas kernel dan keadaan dorongan. Target 60 saja tidak menunjukkan panas atau Hz panel.

- Penyebab FPS turun dinilai berurutan tiap 5 detik: batas panas kernel, GPU minimal 90%, panel XArena minimal setengah inti,
  CPU minimal 85%, lalu lainnya. Patah dinilai dari PSI memori dan penyimpanan, `allocstall`, dan CPU per UID. Ini perkiraan.
- Laiknya eksperimen satu variabel, perbandingan membutuhkan sesi minimal 3 menit dengan game, target dan kondisi
  daya yang sama. Kartu sebelum/sesudah memakai rata-rata berbobot durasi; hasil lebih tinggi memerlukan kenaikan
  ≥4 FPS atau penurunan sampel FPS rendah ≥10 poin tanpa memburuk di metrik satunya, minimal dua sesi tiap sisi.

## Fitur Smart

Lihat [SMART.md](SMART.md) untuk syarat data, penilaian, hasil uji, dan biaya. Analisis riwayat berjalan di
WebUI saat dibuka. `route_sample()` membaca rute pada awal, saat pembacaan histogram dan akhir sesi. Saat keluar,
`internet_path()` memverifikasi jaringan aktif. Nomor langganan hanya dipakai sementara untuk memetakan slot.

Di dalam `bridge.sh`, `charging/recovery.sh` dan `charging/idle.sh` menyimpan catatan pemulihan cas,
permintaan pemeliharaan dan verifikasi pekerja di
`/dev/rs4-xarena-bypass/{charge_recover,rest,heal}`. `journal.sh` menyediakan `rs_worker_pid()` untuk
diagnostik dan pemulihan. `smart.sh health report` hanya membaca. `manual` dan `auto` memakai lock bersama,
validasi akhir dan penggantian atomik dalam `/data/adb/rs4-compat-settings/health/`. Hanya `auto` memperbarui
penanda mingguan dan merotasi 12 ringkasan; `manual` mengganti `manual.txt`.

## Bypass charging

- `TemperatureManger` milik SmartPanel membaca `tran-auto-test/pcb_temp` yang tidak ada di RS4, lalu mengulang tanpa jeda dan
  menghabiskan satu inti CPU. `bridge.sh` memperingatkan setelah dua sampel tinggi. Sinyal berhenti hanya dikirim jika
  sakelar kemudian terbaca OFF dan beban masih tinggi. Tidak ada penulisan OFF sementara atau ON otomatis.
- Add-on Vector opsional `panel/` menangani jalur ON di dalam proses SmartPanel. Pada APK 17.0.0.244, `classes2.dex`,
  `TemperatureManger$startListenerTemperature$1.invokeSuspend` (`0x194484`) kembali ke pemeriksaan coroutine bila
  `Utils.readInStream(String)` mengembalikan ≤0. SmartPanel hanya menunggu 10 detik jika pembacaan berhasil.
- Sejak 1.1, `PanelGuard` memeriksa `/sys/class/power_supply/tran-auto-test` dengan `lstat` sebelum
  `TemperatureManger.startListenerTemperature()` (`0x1947c8`). Hanya `ENOENT` yang membatalkan peluncuran tugas
  khusus `pcb_temp`. Jika jalur ada atau hasilnya meragukan, kode asli berjalan. Sekali per permintaan mulai,
  bukan per frame. Daftar pendengar, pembatalan tugas dan jalur keluar asli tetap berjalan. `addListener`
  satu-satunya pemanggil langsung di APK ini; Vector membatalkan optimasi metode itu agar salinan inline
  tidak melewati pemeriksaan. `Utils.readInStream` juga dipakai untuk kecerahan dan tidak lagi disentuh.
- XArena dan Video sama-sama bisa memanggil `BypassChargingManager.enter`. Anjuran pompa pendingin juga
  memakai pembaca yang sama pada perangkat dengan `persist.tr_thermal.pump.support`. Di RS4 tidak ada antarmuka
  sensor tersebut. Mengganti suhu saja tidak menyelesaikan `ibat` dan `ambient_temp_update` yang juga hilang.
  Nilai positif bisa memicu pengendali kedua lewat `byPassStatus`. Add-on tidak menyuplai suhu pengganti atau
  menulis ke charger. Jembatan RS4 hanya meminta jeda saat **game** terverifikasi di depan.
- Pencocokan saat pemuatan: paket, proses, UID, perangkat, build, jalur, ukuran APK dan tanda tangan metode.
  [Pemeriksaan SmartPanel](SMARTPANEL.md) membedakan log Vector untuk pemasangan hook dan pencegahan pertama,
  beban CPU panel (kolom 8 trace, persen **satu inti**), gate, arus, FPS dan frame ≥50 ms. GPU penuh juga bisa
  menurunkan FPS. Belum ada jaminan hasil saat bermain dari uji tanda tangan metode saja.
- `PanelLite` 1.2 menyaring kunci tertentu di dua metode `THubImpl` milik SmartPanel. `getTranSdkFwkConfigInt`
  menangani LED, tombol bahu, pompa, kipas dan, bila aplikasinya tidak ditemukan, Ella. `getSystemProperties(String)`
  menangani varian LED Note dan SmartKey lalu melepaskan hook setelah kedua pembacaan pertama di `FeatureOptions`.
  Tidak ada penulisan properti Android. Pengecekan `tran_gpu_service`, MFRC, Pixelworks dan `Utils.isGT50()`
  tetap milik XOS.
- Seusai `LifecycleManager.initPlugin`, periksa nama kelas utama, paket, versi 170000244 dan ukuran 1.777.660 byte
  sebelum memasang filter pada class loader Video. Hanya `NameNotFoundException` yang mengaktifkan filter paket.
  `videomode.g.c()` (`0x905a0`) dilewati sebelum menandai sambungan Ella tertunda, sedangkan
  `videomode.command.b.isSupportAiCaption(Context)` (`0x944f4`) menjawab `false` bila penerjemah tidak ada.
  Hook Video dilepas saat `destroyPlugin` atau `rollbackPlugin` untuk paket itu. Pengujian siklus hidup memakai
  simulasi Vector; periksa PSS proses asli setelah beberapa kali membuka dan menutup Video.
- Penanda game diverifikasi ulang lewat UID, PID, nama proses dan cpuset. `focus.sh` menulis tanda hidup ke RAM pada
  siklus game. Jika lebih dari 6 detik, atau panel notifikasi terbuka, cek status TOP dengan batas waktu satu detik.
- Bypass mengikuti sakelar XArena dengan syarat: adaptor minimal 18 W, baterai minimal 20%, suhu 15 sampai di bawah 45 °C.
  Gangguan singkat membuatnya mencoba lagi, bukan berhenti untuk seluruh match.
- Kontrol yang sama dipakai XOS untuk batas pengisian. Kepemilikan dikenali dari waktu tulis, dan jeda milik XOS tidak direbut.
- `gate=1` hanya membuktikan permintaan diterima driver. Mulai detik keenam, sampel arus yang sudah dibaca pekerja
  dipakai untuk memeriksa jeda (arus masuk paling banyak 100 mA, sama seperti Beranda). Jika arus masih masuk,
  ada satu peringatan dan hasil pemulihan saat arus turun. `gate=0` membuktikan jeda lepas, bukan laju pengisian berikutnya.
- Pengaman memeriksa pekerja tiap 4 detik. Tanda hidup berumur minimal 12 detik tetap memicu pelepasan. Pembacaan
  kosong diulang sekali setelah 20 ms karena bisa bertepatan dengan penulisan. Penanda `rescue` di RAM berisi
  stempel permintaan sehingga pelepasan oleh pengaman tidak dilaporkan lagi sebagai perubahan oleh pihak lain.
- Setelah sinyal ke SmartPanel, hasilnya diperiksa dari sampel CPU berikutnya pada proses yang sama.
  Di bawah 60% satu inti berarti beban sudah turun. Jika pengukuran terputus, hasilnya tidak diklaim berhasil.

## Voice changer

GVoice adalah model AI yang berjalan di dalam game. Port ini memberi label SELinux yang salah pada modelnya, jadi `apply.sh`
memasang salinan baca-saja dengan label yang benar. Jeda total mikrofon ke keluaran turun dari 530 ke 420 ms dengan potongan
160 ms. Harganya CPU 150% satu inti saat bicara, sebelumnya 110%.

## NFC, TranCharge, dan batas pengisian

- **NFC**: satu izin SELinux yang hilang di port ini.
- **TranCharge**: port tidak punya label servicenya, jadi HAL ditolak dan keluar tiap 5 detik. Label dipasang lewat berkas konteks
  kosong yang memang ada di ROM. `initrc/rs4-boot.rc` menunda layanan itu sampai labelnya siap.
- **Batas pengisian**: XOS mengirim perintahnya, tetapi HAL tidak boleh menulis ke driver. Izin `open write` ditambahkan setelah
  ROM, driver, dan label cocok. Batas, jeda, dan pemulihan tetap diatur XOS.

## Pelacak RAM kernel

Lihat [kernel/pageowner](../kernel/pageowner). Biaya per halaman: inti besar 2.957 → 2.043 ns, inti kecil 5.860 → 3.864 ns.
Manfaatnya terutama saat membuka dan berpindah aplikasi. Belum ada bukti FPS naik.

## Boot dan kode Android

1. HAL TranCharge yang terus gagal membuat Android membatalkan pembaruan sistem Google Play yang tertunda lalu boot sekali
   lagi. Boot kedua memeriksa seluruh `/data` selama 37 detik. Selesai dengan `initrc` di atas.
2. Satu berkas di boot class path diganti tanpa membangun ulang boot image, jadi ART menolak semuanya dan menyusun ulang di RAM
   selama 25 detik tiap boot. `bootimage.sh` meminta `odrefresh` membangun satu set yang cocok di `/data`, sekali saja, 105 MB.

Logo sampai siap: sekitar 155 → 41 detik.

## Aplikasi siap pakai

Play Store mengompilasi kebanyakan aplikasi saat memasangnya, tetapi sebagian terlewat. `appcode.sh` meminta kompiler Android
menyelesaikannya sekali sehari saat HP dicas, layarnya mati dan tidak ada game, baterai minimal 20% dengan suhu di bawah
42 °C. Otomatis juga mensyaratkan papan di bawah 40 °C dan arus bersih −100 hingga <1.000 mA. Diperiksa sebelum
membaca daftar dan di antara aplikasi. Angka ini hanya mengatur kapan tugas latar berjalan. Tiap versi aplikasi dicoba sekali.

## Asisten dan otomasi

- `guide.js` membuat isi bantuan saat diketuk. `smart.js` meminjam pembaca halaman yang sama untuk Doctor.
  Pemeriksaan kondisi memakai `status` dan `monitor`. Tab Game memakai riwayat yang sudah ada. `smart.sh`
  menjalankan pemeriksaan SIM dan tidur pada dua inti kecil berprioritas rendah sesuai permintaan. ID langganan hanya
  untuk mencocokkan data antar layanan Android, tidak diteruskan ke WebUI.
- `bridge.sh` memakai siklus lama untuk membandingkan arus negatif di bawah −100 mA pada minimal tiga sampel
  berselang minimal 30 detik, beserta penurunan kapasitas saat charger online dan gate 0. Jika batas XOS aktif,
  penurunan di sekitar batas (misalnya 90% ke 89%) memulai sampel baru tanpa peringatan. Catatan di RAM dihapus
  saat kondisi berakhir. Saat peringatan dan arus kembali masuk dalam lima menit, log modul menyimpan arus baterai,
  suhu, VBUS, mode, `Thermal_throttle` dan `primary_dvchg/current_now` mentah. Nilai terakhir belum mewakili
  total arus adaptor. Tidak ada perubahan pada driver. Hemat otomatis juga memakai siklus ini.
- Pengukuran RAM menghitung setiap PID sekali pada leluhur pekerja terdekat: gaming, bypass, atau widget.
  PSS APK RS4 tidak termasuk.

## Widget

`widget.apk` menggambar kartu tanpa root. `widget.sh` membaca data yang memerlukan root dan menangani
permintaan dari tombol widget.

- **Kapan bekerja.** Android menulis setiap aplikasi yang pindah ke depan ke `/dev/cpuset/top-app/cgroup.procs`.
  `inotifyd` membangunkan pekerja tepat saat itu, jadi tidak ada pengecekan berkala. Kalau yang di depan adalah launcher,
  ia menunggu 0,45 detik sampai animasinya selesai, lalu mengirim. Diulang tiap 5 detik, dan tiap 15 detik setelah setengah
  menit. Layar mati atau aplikasi lain di depan: tidur sampai ada perpindahan berikutnya.
- **Modul ke aplikasi**: siaran ke penerima yang tidak diekspor, jadi hanya root dan sistem yang bisa mengirimnya. Jawabannya
  jumlah widget ditambah satu. Kalau tidak ada widget di beranda, pekerja diam sampai aplikasinya melapor.
- **Aplikasi ke modul**: berkas kosong di foldernya sendiri, misalnya `do.000034578170.lock.off`, dengan waktunya di depan
  supaya urutannya terjaga. Isinya tidak pernah dibaca, dan nama
  di luar daftar hanya dihapus. Terhapusnya berkas adalah tanda diterima. Kalau 2,5 detik kemudian masih ada, widget
  mengembalikan tombolnya dan menulis bahwa modul tidak menjawab.
- **Kaca buram.** Aplikasi tidak boleh melihat wallpaper. `hud.dex` membuat salinan seperenam belas ukuran yang sudah buram,
  sekali tiap wallpaper berganti: sekitar 1,1 detik CPU, hasilnya 6 KB. Letak kartu dibaca dari daftar tampilan launcher,
  paling sering tiap 10 menit.
- **Menggambar.** Lapisan kaca, cairan, grafik, dan tombol disimpan, dan hanya angkanya yang ditulis ulang. Satu pembaruan
  turun dari 47 ke 2 ms di satu inti kecil. Kacanya dicampur di seperdelapan ukuran, karena tidak ada detail tajam di sana.
- **Sisa waktu** dari dua rata-rata mAh per jam, tidur ikut dihitung: sekitar satu setengah hari dan satu setengah jam terakhir.
  Android di ROM ini tidak menyimpan perkiraan sendiri. Sisa waktu main memakai arus rata-rata match terakhir.
- **Melepas memori.** `Canvas` dan `RemoteViews` masing-masing menahan satu salinan gambar, 0,9 MB, sampai Java membersihkan
  memori. Selama beranda tampil itu menumpuk sampai 36–41 MB. Sekarang salinan untuk launcher dibuat sendiri dan keduanya
  langsung dilepas, jadi RAM rata di 15–17 MB.
- **Beban** satu widget Lengkap, pekerja dan aplikasinya dijumlah:

  | Keadaan | CPU |
  | --- | --- |
  | Di luar beranda | 0 ms, dan 1–2 ms tiap ganti aplikasi |
  | Datang ke beranda | 40–70 ms, sekitar 0,2 detik kalau Android sempat menghentikan aplikasinya |
  | Beranda tampil, setengah menit pertama | sekitar 0,9% satu inti kecil |
  | Beranda tampil, sesudahnya | 0,3–0,5% satu inti kecil |
  | Pemakaian biasa 4 menit, 13 kali ke beranda | 1,1 detik |

  RAM (PSS): aplikasi 15–17 MB selama beranda tampil dan sekitar 10 MB setelah lama ditinggal, pekerja 2,2 MB. Beban
  `system_server` tidak bisa dibedakan dari keadaan tanpa kiriman.

## Log diagnostik

- `journal.sh` menulis satu baris `waktu_ms|tingkat|sumber|pesan` saat ada kejadian, tanpa pembaca logcat menetap.
  `events` di direktori setelan diputar saat mencapai 16 KiB, dengan satu salinan `events.old`. Penulis berbagi kunci
  terpisah dari kunci pekerja. `flock -n` dicoba lagi setelah 20 lalu 40 ms jika sibuk. Jika gagal menyimpan,
  `events.missed` menampung satu waktu terakhir jika memungkinkan. WebUI meminta hingga 140 baris modul lewat
  `action.sh page logs`, ditambah penanda log tidak lengkap bila ada.
- Tingkat `I` (informasi), `S` (langkah berhasil), `W` (peringatan), `E` (gagal). Filter Masalah hanya mengambil
  `W` dan `E`. Salinan memuat milidetik agar dua kejadian dalam detik yang sama bisa diurutkan.
- APK menyimpan hingga 48 kejadian di preferensi privat. Saat terjadi exception yang tidak tertangani, jenis dan lokasi
  kode dicatat sebelum penangan Android dilanjutkan. Isi pesan exception dan isi kartu tidak ikut disimpan.
  `Feed` yang tidak diekspor menjawab `LOG` atau `CLEAR` melalui broadcast eksplisit, tanpa menggambar ulang widget.
- WebUI menyimpan 24 kesalahan terakhir di penyimpanan lokal manager, termasuk saat perintah tidak sampai ke modul.
  Tampilan menggabungkan ketiganya sesuai waktu. **Salin tampilan** hanya menyalin hasil filter. `action.sh logs clear`
  menghapus log APK dan modul, lalu WebUI membersihkan catatan lokalnya.

## Pengaman boot

`bootguard.sh early` dijalankan paling awal di `post-fs-data.sh`. Catatan dinaikkan dan disimpan ke penyimpanan sebelum hal lain.
`bootguard.sh settled` menghapusnya kalau `system_server` masih proses yang sama 60 detik setelah boot selesai. Pada percobaan
ketiga setelah dua kegagalan, berkas `disable` dibuat dan `initrc` disusun ulang tanpa modul ini. Restart yang diminta pengguna
dikenali dari `sys.powerctl`. Menurut log dua boot, `post-fs-data.sh` selesai dalam 1,46 detik dengan pengaman ini dan 1,40
detik tanpanya.

## WebUI

- `ksu.exec()` membekukan halaman sampai perintahnya selesai, `ksu.spawn()` tidak. Tiap halaman memakai satu shell, semua
  bagiannya dikerjakan bersamaan, dan jawaban terakhir ditampilkan dulu dari ingatan halaman. Tiap bagian adalah satu baris,
  dengan barisnya sendiri disambung karakter `\x1f`.
- **Pembacaan tidak lewat manager.** Manager (diuji di ReSukiSU 4.2.0-rc3) meneruskan setiap baris dan akhir setiap perintah ke
  halaman yang memintanya, juga setelah halaman itu ditutup, lalu crash. Karena itu perintahnya hanya memulai pembaca di
  belakang dan selesai dalam sekitar 57 ms. Hasilnya ditulis ke `webroot/live`, dan halaman mengambilnya dengan `fetch`. Kalau
  itu tidak bisa, halaman kembali ke cara lama.
- **Menutup.** Halaman yang sudah disentuh menangkap tombol kembali: lembar yang terbuka ditutup dulu, lalu pembacanya
  dihentikan, dan halaman keluar sendiri lewat `ksu.exit()`. Diuji 66 penutupan di 11 momen berbeda tanpa crash. Dengan cara
  v3.2, 5 dari 24 berakhir crash di keadaan yang sama.
- `tr` bawaan Android berputar tanpa akhir kalau proses yang berkasnya sedang dibaca dari `/proc` berakhir di tengah
  pembacaan. `cat`, `grep`, `sed`, dan `awk` tidak. Berkas seperti itu hanya dibaca dengan kemampuan shell sendiri, dan
  `tests/ui.js` menolak kebalikannya.
- Tiap program luar makan sampai 20 ms saat CPU santai, jadi `action.sh` memakai kemampuan bawaan shell sebanyak mungkin.
  Diukur di dalam WebView sampai semua bagian lengkap: Beranda 626–670 ms dan Gaming 575–658 ms. Di v3.0 masih 1.569–1.739
  dan 1.039–1.082 ms.
- Hanya transform, opacity, dan garis yang dianimasikan, dan semuanya mengikuti setelan kurangi animasi Android.
- Semua warna diturunkan dari dua sudut warna OKLCH di `style.css`.
- Perintah hanya boleh berisi kata biasa, dan setiap nama serta nilai diperiksa lagi di `control.sh` terhadap daftarnya sendiri.
  Halaman ini tidak memuat apa pun dari internet.

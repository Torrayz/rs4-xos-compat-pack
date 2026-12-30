# Catatan teknis

Untuk yang ingin tahu cara kerjanya, atau ingin memindahkan bagian tertentu ke HP lain. Semua angka diukur pada satu itel RS4
(`itel-S666LN`, MT6789, XOS 17 build `000470054`, kernel Aetherium 4.5) di bulan Desember 2026.

- [Susunan](#susunan) · [Mesin gaming](#mesin-gaming) · [Mode XArena](#mode-xarena) · [Panas](#panas)
- [Overlay](#overlay) · [Kunci panel](#kunci-panel-notifikasi) · [Anti salah sentuh](#anti-salah-sentuh) · [Resolusi](#resolusi-game) · [Saran match](#riwayat-dan-saran-match)
- [Bypass](#bypass-charging) · [Voice changer](#voice-changer) · [Layanan XOS](#nfc-trancharge-dan-batas-pengisian)
- [Kernel](#pelacak-ram-kernel) · [Boot image](#boot-dan-kode-android) · [Aplikasi](#aplikasi-siap-pakai) · [Widget](#widget) · [Pengaman boot](#pengaman-boot) · [WebUI](#webui)

## Susunan

| Berkas | Tugas |
| --- | --- |
| `focus.sh` | Mesin gaming: mengenali game, mengikuti mode XArena, mengembalikan semuanya |
| `cpu.sh`, `turbo.sh`, `play.sh` | Bagian yang dipakai mesin gaming: governor, panas dan riwayat, hal lain yang datang dan pergi bersama game |
| `bridge.sh` | Bypass charging |
| `hud.dex` | Overlay. Sumbernya di `hud/src` |
| `widget.sh`, `widget.apk` | Widget beranda: pekerjanya, dan aplikasi yang menggambar. Sumber aplikasinya di `widget/` |
| `journal.sh` | Catatan kejadian modul dan pengambilan log privat APK saat diminta |
| `control.sh`, `action.sh`, `monitor.sh` | Yang dipanggil WebUI dan tombol overlay |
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

| Mode | CPU | Batas panas papan | Latensi bangun CPU | Lainnya |
| --- | --- | --- | --- | --- |
| Hemat Daya | Governor harian | Bawaan | Bawaan | |
| Seimbang | Governor harian | `rs4_lite` | maks. 1050 µs | |
| Performa | `performance` | `rs4_game` | maks. 150 µs | Aplikasi latar dibatasi ke inti 0–1 |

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

- Yang dilonggarkan hanya batas **papan**. Batas chip 85 °C, pembatas pengisian, peringatan HAL, dan trip kritis kernel tetap.
- Performa mundur ke lite di papan 58 °C atau baterai 48 °C, dan ke batas vendor di 61 °C atau 50 °C. Seimbang mundur di
  55 °C atau 46 °C. Sensor yang tidak terbaca dianggap panas.
- Tanpa proteksi bawaan yang bisa diverifikasi, pelonggaran tidak dipakai sama sekali.

## Overlay

`hud.dex` dijalankan `app_process` sebagai root hanya selama game tampil. Tidak ada APK, jendela, atau konteks GPU. Ia
menggambar satu layer SurfaceFlinger dengan CPU, lalu perangkat keras layar menumpuknya di atas game. Android 17 menolak
WindowManager untuk proses seperti ini.

- **FPS** dari tabel FPSGO kernel. **Suhu, CPU, GPU, RAM, daya** dari berkas kernel yang tetap terbuka.
- **Ping** dari `NETLINK_SOCK_DIAG`: RTT yang sudah diukur kernel untuk koneksi TCP milik UID game. Dipilih koneksi yang
  paling baru aktif dan bukan port web. Tidak ada paket yang dikirim. Dibandingkan dengan `ss`: 57 dan 57,0 ms, 45 dan
  45,2 ms. Biayanya 1,4 ms CPU tiap 5 detik.
- **Sisa waktu** dari `charge_counter` dibagi rata-rata arus tiga menit terakhir, dikurangi 2%.
- **Beban**, diukur 20 detik per keadaan di layar uji: versi mini 0,85% satu inti kecil (v3.1: 0,90%), halaman FPS 1,35%,
  Kondisi 1,15%, Alat 0,90% (panel v3.1: 1,30%). Sensor yang tidak sedang ditampilkan tidak dibaca. RAM 41 MB, 23 MB di
  antaranya salinan boot image yang tidak bisa dibagi oleh proses mandiri. Pengaruhnya ke FPS di dalam game belum diukur.
- **Mode XArena** hanya ditampilkan, dari berkas yang ditulis mesin gaming begitu modenya berganti. Tombol yang juga ada di
  XArena sengaja tidak dipasang di sini, lihat [XARENA.md](XARENA.md).
- Sentuhan lewat saluran InputDispatcher sendiri yang ditandai tepercaya, jadi game tidak menganggap layarnya tertutup.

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
yang tidak berkategori game Android menjawab `is not of game type`. `control.sh` memeriksa hal yang sama lebih dulu. Paket yang
pernah diubah dicatat di `scaled`, supaya `uninstall.sh` bisa mengembalikannya.

## Riwayat dan saran match

Satu berkas per sesi, 30 sesi terakhir. Kembali ke game yang sama dalam 3 menit melanjutkan sesi, kecuali resolusinya berbeda.

| Baris | Isi |
| --- | --- |
| `M` | Waktu, paket, mode, menit, FPS, target, % di bawah target, suhu, lima penghitung penyebab, 1% terendah, patah, GPU |
| `P` | Maksimal 60 titik grafik: rata-rata, terendah, suhu papan |
| `H` | Rentang waktu yang berisi frame 50 ms atau lebih |
| `S` | Patah menurut penyebab: RAM, penyimpanan, aplikasi latar, game sendiri |
| `D` | Resolusi, jaringan, baterai awal dan akhir, % waktu dicas, mA rata-rata, pilihan panas dan aplikasi latar, ping |

- Penyebab FPS turun dinilai berurutan tiap 5 detik: batas panas kernel, GPU minimal 90%, panel XArena minimal setengah inti,
  CPU minimal 85%, lalu lainnya. Patah dinilai dari PSI memori dan penyimpanan, `allocstall`, dan CPU per UID. Ini perkiraan.
- Saran dihitung di WebUI, tidak ada proses tambahan. Perbandingan hanya memakai sesi minimal 3 menit dari game yang sama, dan
  hanya **satu** hal yang boleh berbeda. "Membantu" berarti naik minimal 4 FPS atau waktu di bawah target turun minimal 10 poin.

## Bypass charging

- `TemperatureManger` milik SmartPanel membaca `tran-auto-test/pcb_temp` yang tidak ada di RS4, lalu mengulang tanpa jeda dan
  menghabiskan satu inti CPU. `bridge.sh` mengenali pola itu dan meminta pengelolanya berhenti lewat sinyal milik panel sendiri.
- Bypass mengikuti sakelar XArena dengan syarat: adaptor minimal 18 W, baterai minimal 20%, suhu 15 sampai di bawah 45 °C.
  Gangguan singkat membuatnya mencoba lagi, bukan berhenti untuk seluruh match.
- Kontrol yang sama dipakai XOS untuk batas pengisian. Kepemilikan dikenali dari waktu tulis, dan jeda milik XOS tidak direbut.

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
menyelesaikannya sekali sehari saat HP dicas, layarnya mati, baterai minimal 20%, dan suhunya di bawah 42 °C. Tiap versi aplikasi
dicoba sekali saja.

## Widget

Dua bagian yang sengaja dipisah. `widget.apk` menggambar, tanpa izin dan tanpa root. `widget.sh` membaca yang hanya bisa
dibaca root, dan mengerjakan permintaan tombolnya.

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
  terpisah dari kunci pekerja. WebUI meminta hingga 140 baris modul lewat `action.sh page logs`.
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

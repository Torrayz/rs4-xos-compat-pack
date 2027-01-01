# SmartPanel di itel RS4

**1 Januari 2027 · XOS 17 build 000470054 · SmartPanel 17.0.0.244 · RS4 Pack 3.5**

**Hasil uji awal:** SmartPanel Lite 1.2 mencegah pembaca `pcb_temp` yang sebelumnya mengulang tanpa jeda
saat bypass aktif. Dalam 125 detik dengan bypass terverifikasi, SmartPanel memakai rata-rata **6,6% satu
inti**. Profil Performa XOS 54 °C teramati saat MLBB dibuka kembali setelah ganti mode manual.

## Yang sudah terukur

- Ketiga plugin **Game, Video, Sosial** termuat dalam proses SmartPanel. Salinan aktifnya sama persis dengan APK
  ROM. Overlay XOS aktif. Ada empat pengendali tampilan, termasuk panel biasa.
- Pegangan kanan benar-benar terlihat saat pemeriksaan: **24 × 108 piksel, opasitas 50%**. XOS menjalankan
  `FloatingWindowService` di proses terpisah dan meneruskan usapan ke SmartPanel. Karena itu
  `panelDisabled=true` pada pegangan internal aplikasi bisa muncul bersamaan dengan `shouldShow=true`,
  `isShowing=true` dan `visibility=VISIBLE` di layanan XOS. Tidak perlu mengaktifkan pegangan kedua.
- Sesi MLBB `1798747498` sebelum perbaikan: **43 menit, 106,6/119,0 FPS** rata-rata sampel, 368 frame ≥50 ms.
  Panel rata-rata **102,9% satu inti**, ≥80% pada 375 dari 388 sampel. GPU ≥90% pada 81 sampel.
  Suhu puncak papan 50 °C, baterai 40 °C. Log mengonfirmasi `gate=1`, arus 0 mA, dan `gate=0` saat lepas.
  Data ini tidak membuktikan seluruh patah berasal dari SmartPanel.
- Sebagai pembanding, proses lama saat siaga tanpa game mencatat 0 tick tambahan selama 57,5 detik
  dan PSS sekitar 67 MiB. Itu memori proses SmartPanel beserta plugin, bukan biaya add-on.
  APK Lite 1.2 berukuran 15.454 byte dan tidak membuat proses atau timer baru. Biaya add-on sendiri belum terisolasi.

### Ringkasan tiga sesi MLBB

| Sesi | Kondisi | FPS aktual / target | CPU panel¹ | Sampel panel ≥80% | Frame ≥50 ms² | Puncak papan / baterai |
| --- | --- | --- | --- | --- | --- | --- |
| `1798747498` | Sebelum Lite, 43 menit bermain, kabel terhubung | 106,6 / 119,0 | 102,9% | 375/388 | 368 / 264.114 | 50 / 40 °C |
| `1798756075` | Lite, 6 menit login dan sesi awal, kabel terhubung pada 93% sampel, ganti mode | 114,1 / 118,8 | 4,4% | 0/72 | 50 / 35.548 | 46 / 39 °C |
| `1798756841` | Lite, buka lagi selama 3 menit, tanpa kabel | 109,0 / 117,9 | 0,14% | 0/42 | 138 / 19.366 | 44 / 38 °C |

¹ Rata-rata sampel bilangan bulat di trace modul. CPU adalah persentase **satu inti** untuk seluruh
proses SmartPanel. Beberapa thread bisa berjalan bersamaan. Angka 6,6% di atas dihitung langsung dari
selisih waktu CPU pada bagian sesi kedua ketika bypass aktif, bukan rata-rata seluruh sesi.

² Jumlah frame lambat dibandingkan semua frame dalam histogram yang tersedia. Pengambilan histogram
dimulai setelah fase awal dan bisa terputus ketika game pindah ke latar. FPS berasal dari FPSGO.
Durasi, adegan, mode dan status kabel berbeda. Hasil ini belum mengukur kenaikan FPS yang disebabkan
Lite atau membuktikan 120 FPS stabil selama pertandingan.

### Uji perangkat setelah reboot · 05.24–05.44 WIB

- Vector aktif hanya untuk SmartPanel pengguna 0. Proses baru PID 5952 memuat Lite, pegangan terlihat, empat
  pengendali terdaftar. Selama 59,69 detik siaga panel memakai 0,15% satu inti, PSS 45–48 MiB. Saat game
  aktif PSS sempat sekitar 74 MiB. Isi plugin dan penggunaan swap berbeda sehingga belum bisa menyimpulkan
  berapa RAM yang dihemat.
- Log mencatat kedua pemeriksaan LED, SmartKey, tombol bahu, pompa, kipas magnetik dan Ella di XArena
  disaring. Filter Video baru menunggu pemuatan plugin pada saat pengecekan.
- Log Vector 05.28.19: `tran-auto-test tidak ada, pembaca pcb_temp tidak dimulai`. Adaptor dilaporkan
  45 W. Modul memverifikasi `gate=1` dengan arus 0–2 mA. Saat konfirmasi game di depan sempat hilang,
  driver melepas jeda (`gate=0`), lalu kembali menerima jeda saat game terkonfirmasi dan sakelar masih ON.
- Pada rentang 05.28.49–05.30.54, CPU panel bertambah 828 tick dalam 125,13 detik. Di bagian trace
  detik aktif 54–159, 21 sampel rata-rata 111,6/120 FPS, empat di bawah 108 FPS. Beban panel tertinggi
  di sampel itu 56% satu inti. Histogram detik 77–107 dan 107–137 memuat 1 dan 41 frame ≥50 ms.
  Suhu maksimum di sampel ini: papan 46 °C dan baterai 38 °C. Belum ada bukti 120 FPS stabil.
- **Pemetaan termal belum terpilih saat login.** TranUSF memuat kedua rute. Saat MLBB di depan dan
  `multi=false`, XArena menyimpan `transsion_game_function_mode=2` di Secure, tetapi mesin termal membaca
  `Current game function mode: 0` dan memilih `scene_game`. Mode game aktif (`Current game mode: 1`)
  berbeda dari pilihan profil.
- **Uji ganti mode:** 05.32.34 Seimbang (`rs4_lite.conf`), 05.33.53 Performa (`rs4_game.conf`).
  Kedua perpindahan terverifikasi di modul. Setelah keluar, nilai fungsi TranUSF sudah 2, sama dengan XArena.
  Saat itu `defaultScene` karena MLBB sudah di latar. Tidak ada rekaman scene tepat sesudah perpindahan.
- **Ringkasan sesi `1798756075`:** rata-rata 114,1/118,8 FPS dari 72 sampel. Beban panel rata-rata 4,4%
  satu inti menurut trace bilangan bulat, puncak 56%, tidak ada sampel ≥80%. Tidak tercatat pembatasan
  kernel atau XOS dalam 342 pemeriksaan. Ada 50 frame ≥50 ms sepanjang histogram yang tersedia. Pada
  detik 315–373, 13 sampel rata-rata 119,2/120 FPS; histogram detik 317–380 mencatat nol frame ≥50 ms.
  Bagian akhir mencakup dua mode. Baterai 46% → 46%, puncak 39 °C. Pukul 05.34.20 `gate` kembali 0
  setelah game tidak lagi di depan. Kabel sudah terlepas saat pemeriksaan berikutnya, jadi arus pengisian
  setelah keluar belum terkonfirmasi.
- **Buka kembali tanpa reboot, sesi `1798756841`:** pukul 05.40.46 modul mencatat `scene_game_performance_mode`,
  `depan=game`, `mode=2`, `multi=false`, layar 120 Hz, papan 42 °C. Konfigurasi yang dimuat meminta batas
  layar pertama pada suhu **papan** 54 °C. Profil terpilih tanpa memanaskan HP ke ambang tersebut.
  Tidak ada indikasi batas kernel atau XOS pada 206 pemeriksaan, tetapi 7 dari 42 sampel FPS tetap di bawah
  90% target. Ini bukti rute bekerja **setelah pergantian manual**. Sinkronisasi otomatis saat pertama
  membuka MLBB setelah reboot dilacak di [#11](https://github.com/Torrayz/rs4-xos-compat-pack/issues/11).

### SmartPanel Lite 1.2

Lite menyaring fitur saat SmartPanel menentukan dukungan atau menyiapkan layanan. APK XOS, daftar pintasan,
pengaturan pengguna dan plugin asli tetap tersedia untuk rollback. Jumlah entri perintah di bawah adalah
inventaris ROM, bukan jumlah tombol yang seharusnya muncul setelah reboot.

- **XArena:** lewati pengendali LED gaming dan daftar efek model Note. ROM memasang kedua penanda dukungan
  walaupun antarmuka LED RGB untuk game tidak ditemukan. Sakelar efek MLBB sudah bernilai 0 saat audit.
  Lite juga langsung menjawab tidak didukung untuk tombol bahu, FlexButton, kipas magnetik dan pompa.
  Sebagian opsi ini sudah mati di ROM, jadi penghematan tambahannya bisa kecil.
- **Ella:** bila `com.transsion.aivoiceassistant` tidak terpasang untuk pengguna 0, lewati kontrol game
  Ella dan sambungan Identifikasi Lagu. Plugin Video awalnya memeriksa aplikasi saat masuk mode, tetapi
  saat panel dibuka ada jalur kedua yang bisa mencoba menyambung lagi.
- **Subtitle AI:** bila `com.zaz.translate` tidak terpasang, lewati permintaan metadata berulang dari Video.
  Status paket diperiksa saat plugin dimuat. Bila salah satu aplikasi dipasang kembali, muat ulang plugin
  atau restart HP agar statusnya terbaca ulang.
- **Sudah disaring XOS:** penghubung jam mensyaratkan model `Infinix X6891`. Layanan `tran_gpu_service`
  untuk interpolasi tidak ditemukan, begitu pula penanda MFRC dan Pixelworks. Ini terpisah dari 120 Hz asli.
- **Batas hasil:** tidak ditemukan bukti pekerjaan tanpa jeda seperti `pcb_temp` untuk fitur tambahan ini.
  Penghematan per fitur dan perubahan tombol masih perlu pengujian interaktif.

## Cara membaca hasil

Pemeriksaan mencakup **45 entri perintah** dari empat `initToolMap`: 6 + 13 + 14 + 12.
Ada perintah yang dipakai bersama. Beberapa menu tambahan seperti AI, Hub Pintar dan pengaturan sentuhan
berada di luar peta ini. Ketersediaan tombol dapat berubah menurut aplikasi, negara, aksesori dan konfigurasi XOS.

**Terukur** berarti ada bukti dari perangkat atau sesi sebelumnya. **Jalur ada** berarti kode dan tujuan yang
diperiksa tersedia; hasil sentuhan, suara, file, maupun layanan online masih perlu dicoba. **Bersyarat**
berarti ada syarat tambahan. **Terbatas** berarti ditemukan bagian yang tidak tersedia atau dimatikan ROM.

## Panel utama · 6 perintah

Di konfigurasi panel biasa tersimpan lima alat dan delapan pintasan aplikasi. Sakelar panel, Sosial dan
Video bernilai aktif (`smart_panel_status=4369`); masing-masing mode baru tampil saat syaratnya terpenuhi.

| Fitur | Hasil | Bukti atau langkah uji |
| --- | --- | --- |
| Tangkap layar · `screen_shot` | Jalur ada | `TakeScreenshotService` aktif dan izin `screencapture.IDENTITY` diberikan. Periksa gambar di Galeri. |
| Rekam layar · `screen_record` | Jalur ada | `RECORDER_SERVICE` mengarah ke `RecordingService`. Periksa hasil rekaman singkat dan suara. |
| Rekam suara · `audio_recorder` | Jalur ada | `FullRecordShortcutActivity` tersedia. Cek putar ulang hasil rekaman. |
| Anti Intip · `prevention_peeping` | Jalur ada | `PeekProofService` dan izin yang diperlukannya tersedia. Cek area redup dan pemulihan. |
| Jendela mengambang · `flow_window` | Bersyarat | API MultiWindow v51 dan aplikasinya tersedia. Aplikasi tujuan harus mendukungnya. |
| Kunci layar · `lock_screen` | Bersyarat | Memanggil `goToSleep`. Tidak ada di lima alat tersimpan. Berbeda dari kunci dalam game. |

### Fitur lain di panel utama

| Fitur | Hasil | Bukti atau langkah uji |
| --- | --- | --- |
| Usap, posisi, ukuran, transparansi, sembunyikan, rotasi | Terukur sebagian | Pegangan kanan terlihat dan pemantau gestur terdaftar. Coba usap, tutup, lalu ulangi dalam orientasi lain. |
| Cari, tambah, urutkan, hapus pintasan, aplikasi kembar | Bersyarat | Penyimpanan pintasan terisi dan jalur edit ada. Coba pindah satu ikon lalu kembalikan. Dukungan aplikasi kembar per aplikasi. |
| Bagi layar dan seret lintas aplikasi | Bersyarat | MultiWindow dan `drag_share` tersedia. Bergantung pada dua aplikasi yang dipakai. |
| Catatan baru, pindai, volume virtual | Bersyarat | Buku Catatan dan SmartScan terpasang. Ada jalur catatan dan cek kamera. Tidak semua label merupakan tombol aktif di versi ini. |
| File terbaru, dokumen, foto, bagikan | Jalur ada | `convenient_file` aktif dan pengelola file tersedia. Cek dengan file contoh. |
| Hub Pintar, seret, papan klip, pilih banyak, tutorial | Mati di setelan | `transsion_transfer_switch=0`. Halaman setelannya tersedia. |
| Saran skenario, ekstraksi teks, ringkasan, tulis ulang | Bersyarat | Model OCR di APK, AtomicBrain, AI Core dan AI Writing ada. Model bahasa, aplikasi sumber dan hasil belum diuji. |
| Terjemahan layar penuh dan takarir | Terbatas | Jalur yang meminta `com.zaz.translate` tidak punya tujuan di pengguna 0. Fitur penerjemah panggilan memakai jalur berbeda. |

## XArena · 13 perintah

| Fitur | Hasil | Bukti atau langkah uji |
| --- | --- | --- |
| `screen_shot`, `screen_record` | Jalur ada | Layanan yang sama dengan panel utama. Coba dari dalam game jika diperlukan. |
| Wi-Fi · `beeline_wifi` | Jalur ada | SmartPanel punya izin Wi-Fi. Cek status tanpa mengubah SIM. |
| Pilih & Cari · `beeline_strategy` | Bersyarat | Tujuan browser tersedia. Hasil pencarian perlu internet. |
| Bersihkan memori · `clear_ram` | Jalur ada | Kode memanggil penutupan aplikasi latar. Belum dijalankan saat pemeriksaan ini. |
| Bermain dengan layar mati · `lock` | Bersyarat | Memakai lapisan kunci game, pemantau telepon dan kecerahan. Cek buka kembali dan pemulihan. |
| Tombol Ajaib · `magic_button` | Terbatas | Dukungan `ro.tr_game.magic_button.support=0`. |
| Inversi warna · `reverse_color` | Bersyarat | Opsi tergantung game, terkait PUBG. Tidak sama dengan filter tampilan MLBB. |
| Pengubah suara · `game_changer` | Terukur | Model dan jalur GVoice pernah diuji, aktivitas GameSpace ditemukan, log modul merekam potongan 160 ms. Pemrosesan suara juga memakai CPU. |
| Jangan Ganggu · `not_disturb` | Jalur ada | Pengendali notifikasi dan akses kebijakan tersedia. Cek notifikasi kembali sesudah keluar. |
| Bypass · `bypass_charging` | Terukur sebagian | Lite 1.2 mencegah pembaca, gate aktif dengan arus mendekati nol dan lepas saat keluar. Uji isi kembali dengan kabel tetap terpasang masih diperlukan. |
| Hitung Mundur Kebangkitan · `resurrection_countdown` | Bersyarat | Butuh game dan adegan yang dikenali. Periksa saat hero benar-benar menunggu bangkit. |
| Akselerasi Xunyou · `game_accelerate` | Terbatas | Perintah hanya dimasukkan jika `ro.tr_game.xunyou_accelerate.support=1`. Di sini 0. |

### Dasbor, kontrol dan AI XArena

| Fitur | Hasil | Bukti atau langkah uji |
| --- | --- | --- |
| Hemat, Seimbang, Performa, FPS, Hz, suhu dan daya | Terukur sebagian | Layar 120 Hz. Awalnya `scene_game`, lalu `scene_game_performance_mode` ketika MLBB dibuka kembali setelah ganti mode. |
| Kunci dan atur kecerahan | Jalur ada | MediaTek memakai `lcd-backlight`, rentang maksimum 4095 cocok. Jalur `panel0-backlight` khusus Qualcomm. |
| Sentuhan, kontrol kemiringan, zona dan geser tepi | Campuran | Tiga antarmuka sentuh RS4 dan giroskop ada. Area `custom_mistouch` XArena tidak diterapkan FT8057S. Anti salah sentuh RS4 merupakan mekanisme terpisah. |
| Esport, Touch Master, tombol bahu, FlexButton | Terbatas | Esport mati. Fitur khusus tombol dan mesin sentuh tidak terdeteksi. Dukungan kontrol virtual tidak membuktikan adanya tombol fisik. |
| Jaringan, tes latensi, pilih SIM, saran pindah data | Bersyarat | Ada pemilihan data dan uji jaringan. Salah satu penguji memakai `8.8.8.8` dan bisa mengisi 300 ms jika sampel hilang. Dual STA dan multilink v2 mati. |
| Sembunyikan pesan, rentetan, pop-up, titik, tahan atau tolak telepon | Bersyarat | Ada listener dan pengaturan panggilan. Hasil tergantung aplikasi dan keadaan panggilan. |
| Transfer notifikasi ke jam | Terbatas | `com.transsion.healthlife` dan layanan jam yang diminta tidak ditemukan untuk pengguna 0. |
| Filter, bayangan, koreksi warna, perawatan mata | Jalur ada | PQ v1 dan dukungan perawatan mata terdeteksi. Efek visual belum dikonfirmasi untuk semua game. |
| HDR game, resolusi super, interpolasi dan frame ultra | Terbatas | Tidak ada bukti dukungan Pixelworks, MFRC atau SDR-ke-HDR game di port ini. Layar 120 Hz sendiri bukan bukti interpolasi. |
| Audio imersif, langkah kaki, reduksi bising, TWS | Bersyarat | Efek audio JBL dan model `F_AINR` tersedia. Pilihan dipengaruhi game serta perangkat audio. |
| Gamepad, pemetaan tombol, joystick, getaran 4D | Bersyarat | Dukungan gamepad dan motor getar ada. Profil, pengontrol fisik dan respons tiap skill belum diuji. |
| Lampu belakang, kipas magnetik, pompa | Terbatas | Host punya konfigurasi efek lampu, tetapi tidak ditemukan jalur LED RGB game. Kipas mati dan dukungan pompa tidak terdeteksi. |
| Anti-mabuk game | Terbatas | `game_motion_sickness` bernilai 0 meskipun fitur umum ROM bisa berbeda. |
| AI Companion, pengenalan adegan, Pemicu Pintar, paket dan perintah suara | Bersyarat | Peringkat chip 2 dan MediaTek memenuhi filter awal Pemicu Pintar dan Perintah Suara AI. Ada filter game tambahan. Jalur Ella tidak tersedia. Kontrol sentuh lewat suara dimatikan ROM. |
| Kotak Ajaib AI, lari otomatis, ambil otomatis, percepat dialog, cairkan | Terbatas | Menu mensyaratkan peringkat chip 0–1 dan dua paket game tertentu. MLBB tidak termasuk. |
| GameSpace, tambah game, statistik, izin aplikasi, pembaruan saat idle | Bersyarat | GameSpace dan MLBB terdaftar. Riwayat RS4 terbaca. Pembaruan otomatis dan statistik XArena belum diuji. Widget desktop XArena dimatikan konfigurasi. |

## Asisten Video · 14 perintah

| Fitur | Hasil | Bukti atau langkah uji |
| --- | --- | --- |
| `screen_shot`, `screen_record` | Bersyarat | Layanan tersedia. Uji dengan video lokal biasa. |
| Putar di latar belakang · `play_in_background` | Bersyarat | ROM mendukung, ada daftar pengecualian aplikasi. |
| `visual_enhancement`, `ai_hd_enhance`, `ai_color_enhance`, `sdrTohdr` | Terbatas | VEE bernilai 0, VEE Lite dan Smart Media Engine tidak terdeteksi. Pengendali efek video membaca `tran_board_temperature` secara terpisah. |
| Penghemat daya · `power_saving` | Jalur ada | Tujuan pengaturan ditemukan di BatteryLab. Efek konsumsi daya belum diukur. |
| Identifikasi lagu · `listening_song` | Terbatas | `MusicRecognitionService` milik Ella tidak tersedia untuk pengguna 0. |
| Subtitle AI · `ai_subtitle` | Terbatas | Plugin memeriksa metadata `com.zaz.translate` dan mengembalikan tidak didukung jika paket tidak ada. |
| Pesan rentetan dan senyap · `barrage`, `message_dnd` | Bersyarat | Listener terdaftar, tetapi hasil perlu notifikasi masuk saat video diputar. |
| Bypass · `bypass_charging` | Terbatas | Memakai pengendali SmartPanel yang sama. RS4 hanya meminta jeda untuk game di depan. Ikon video bukan bukti bypass driver aktif. |
| Daftar aplikasi dan opsi · `setting` | Jalur ada | 61 entri di daftar lokal video, bukan 61 aplikasi yang sudah diuji. |

Pemisahan iringan musik memanggil `StemSepEntryService` yang tersedia. Pemrosesan audio belum diuji.

## Asisten Sosial dan panggilan · 12 perintah

| Fitur | Hasil | Bukti atau langkah uji |
| --- | --- | --- |
| Penerjemah dua arah · `bidirectional_translator` | Bersyarat | Penerima aksi terdaftar dan dukungan ROM aktif. Butuh bahasa dan panggilan yang didukung. |
| Ringkasan panggilan · `call_summary` | Bersyarat | Penerima aksi, layanan ringkasan, Buku Catatan dan AI Core tersedia. Hasil belum diuji. |
| Rekam suara/panggilan · `voice_recorder` | Bersyarat | Perekam terpasang, dukungan sosial aktif. Hasil audio panggilan belum diuji. |
| Pengubah suara · `voice_change` | Bersyarat | Dukungan sosial ada. Pengujian GVoice dalam game tidak membuktikan hasil panggilan. |
| Perhalus video · `video_beauty` | Bersyarat | Beauty didukung, riasan AI dimatikan ROM. Uji kamera depan terpisah. |
| Cahaya pengisi dan notifikasi senter · `fill_light`, `turbo_flash` | Jalur ada | Kamera depan, flash dan antarmuka senter MediaTek tersedia. Cahaya layar dan flash perlu dibedakan saat uji. |
| Siaran pesan · `smart_broadcast` | Terbatas | Halaman bantuan dan satu pemeriksaan membutuhkan Ella. Pengaturan lain memakai `NotificationPlaybackProvider` dari NexusFlow yang tersedia, sehingga fitur ini perlu diuji terpisah. |
| Mode Intip · `peek_mode` | Bersyarat | Ada penyimpanan dan listener notifikasi. Berbeda dengan filter Anti Intip layar. |
| Status · `whatsapp_status` | Bersyarat | Aksi pengelola file dapat diresolusi. Isi pesan dan media tidak diperlukan untuk pemeriksaan. |
| Portrait Center · `portrait_center` | Terbatas | Dua penanda dukungan kamera tidak ditemukan. Kode mengecek izin baca lalu mencoba `TYPE_SKIN` dari HAL, yang terdeteksi. |
| Opsi, stiker, pembersihan dan pengelolaan rekaman · `settings` | Bersyarat | Ada editor dan tujuan File Manager serta Phone Master. Hasil simpan, bagikan dan hapus belum diuji. |

## Perbaikan pembaca suhu

`TemperatureManger` membaca `/sys/class/power_supply/tran-auto-test/pcb_temp`. Perangkat induknya tidak ada,
termasuk dari ruang mount SmartPanel. Pada hasil ≤0, loop asli langsung mengulang; hanya hasil positif
yang menunggu 10 detik. Memberikan suhu papan lain ke fungsi ini juga akan memicu pembacaan `ibat` dan
`ambient_temp_update` yang tidak tersedia, kemudian bisa mengirim perintah daya kedua.

Sejak **1.1**, add-on memeriksa keberadaan perangkat pada permintaan mulai. Hanya jika sistem memastikan perangkat
tidak ada, tugas pembaca tersebut dilewati. Tidak ada percobaan setiap dua detik seperti di versi 1.0.
Sakelar, pelepasan, batas cas 90%, suhu asli dan perlindungan charger tetap ditangani jalur masing-masing.
Pemeriksaan pemanggil pembaca di host dan tiga plugin tidak menemukan pengulangan yang sama di jalur
kecerahan atau kamera. Ini belum mengukur biaya setiap fitur saat aktif.

**Lulus di luar game:** pencocokan metode dalam APK asli dan plugin Video, simulasi Vector untuk jalur
ada/hilang/error, konfigurasi XArena, pelepasan dan pemuatan ulang filter Video, serta uji jembatan RS4
untuk sakelar, suhu, kepemilikan, pengaman dan pelepasan. Log APK RS4 tidak
memuat tindakan baru yang mengonfirmasi hasil pertandingan. Pengukuran di atas berasal dari log modul.

## Uji singkat

1. Reboot sekali. Cek log `RS4Panel 1.2: siap` pada PID SmartPanel yang baru. Usap sisi kanan dan tutup lagi.
2. Buka latihan MLBB layar penuh, pilih Performa dan grafik yang biasa dipakai. Pakai adaptor minimal 18 W,
   baterai ≥20%, suhu baterai 15 hingga di bawah 45 °C. Bandingkan satu menit bypass OFF dengan dua menit ON
   secara manual di adegan yang sama. Tutup panel selama pengukuran. Akhiri dengan pilihan yang diinginkan.
3. Kembali ke layar utama dan biarkan kabel terhubung 15–20 detik. Catat bila ada patah, tombol tidak merespons,
   posisi pegangan salah atau pengisian belum kembali.
4. Buka panel Video dua kali di pemutar yang didukung. Pastikan panel tetap merespons. Di XArena cek
   apakah efek LED belakang disaring serta kecerahan, pilihan Performa dan pengubah suara tetap tersedia.
5. Dari direktori repo di Termux: `su -c '/system/bin/sh -s' < panel/check.sh`. Pesan `siap` membuktikan
   pemasangan hook. Pesan `lewati` menunjukkan filter fitur benar-benar dipanggil. Cocokkan **pembaca dicegah**
   dengan CPU SmartPanel dan waktu sesi baru. Periksa juga gate, arus, GPU, frame ≥50 ms dan keputusan TranUSF.
   Gate 0 menandakan jeda lepas. Arus positif diperlukan untuk menyimpulkan baterai kembali terisi.

Untuk membatalkan: matikan **RS4 SmartPanel Lite** di Vector, copot hanya `local.rs4.panel`, lalu reboot.
Add-on terpisah dari ZIP KernelSU. Mencopot ZIP saja tidak mencopot add-on.

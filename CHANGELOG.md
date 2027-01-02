# Perubahan

## v3.5 (dalam pengujian)

- **Gaming → Renderer per game** di aplikasi RS4. Pilih Bawaan, GLES Mali atau ANGLE (OpenGL ES lewat Vulkan)
  lalu buka ulang game. Jejak GPU Android ditampilkan terpisah dari pilihan tersimpan. Setelah mengganti driver,
  perbandingan setelan dimulai dari sesi baru.
- **Panel FPS saat main**: respons sentuhan dan jumlah usapan di Alat. Tampil mengatur ukuran, kepekatan,
  interval, peringatan dan visibilitas di rekaman. Mini memilih sampai empat info sesuai urutan ketuk.
  Tiga halaman kontrol digambar saat berubah. Membuka grafik FPS tidak lagi memanggil skrip kontrol.
- Ikon **?** di lima halaman, bagian pengaturan, log, pengaturan overlay, dan RS4 Doctor. Bantuan tersedia offline.
- **Beranda → Asisten RS4**: pemeriksaan suhu, pengisian, ruang, layanan, kedua SIM, statistik layar mati dan match.
  Pembacaan SIM dan statistik tidur hanya berjalan saat dibuka.
- **Fitur Smart (issue #12)**: sepuluh fitur lokal tanpa daemon, alarm, atau internet tambahan.
  - **Gaming**: skor performa beserta bobot dan cakupan, FPS pada target puncak, jeda frame per fase,
    perkiraan suhu papan dan pola aktivitas latar. Saran adaptif membandingkan satu perubahan di sesi sebanding.
    Perubahan resolusi dan profil panas meminta konfirmasi. Detail di **RS4 Doctor · Game**.
  - **Daya campuran**: sesi dengan charger cabut-pasang atau permintaan jeda berubah tetap bisa mendapat
    skor dari 90 poin tanpa menilai konsumsi. Riwayat dan RS4 Doctor menampilkan rincian poin dan sampel daya.
  - **Jaringan**: sesi data baru mencatat slot SIM 1/2 tanpa menyimpan nomor langganan; Wi-Fi, SIM 1 dan SIM 2
    dibandingkan lewat median P50 dan sebaran P90−P50 dari estimasi RTT TCP. Pemilihan jaringan tetap manual.
  - **Pengisian dan pemeliharaan**: laporan **Pemulihan cas** membandingkan arus, tegangan, suhu, mode dan jeda
    sebelum–sesudah kabel disambung ulang (hanya baca). Penyiapan aplikasi otomatis menunggu HP dingin (<40 °C),
    layar mati, dicas, tanpa game/bypass.
  - **Self-Heal**: `focus.sh` dan `widget.sh` yang mati dicoba pulihkan maksimal 3 kali per boot saat HP siaga,
    dengan jeda bertahap dan verifikasi pada siklus siaga berikutnya; widget hanya bila terpasang.
  - **Kesehatan**: tab baru di RS4 Doctor dengan ringkasan mingguan otomatis (maks. sekali per 7 hari, hanya saat
    siaga/dingin/dicas/layar mati tanpa game/bypass, maks. 12 tersimpan) dan satu hasil **Periksa sekarang** terpisah. Data
    tidak tersedia dan satuan/siklus baterai yang belum terverifikasi ditandai, bukan dianggap normal.
- **Kontrol → Otomasi**: Hemat di 15% dan tema malam, keduanya pilihan pengguna.
- Bypass memastikan identitas dan posisi game di layar. Pemeriksaan SmartPanel tidak lagi mengubah sakelar pengguna.
  Catatan daya turun memakai beberapa sampel saat charger terhubung dan jeda mati.
- **SmartPanel Lite 1.2** (tambahan Vector terpisah) mencegah pembaca suhu berulang jika perangkat sensor
  tidak ada dan menyaring fitur XArena serta Video yang tidak didukung. [Hasil tiga sesi MLBB](docs/SMARTPANEL.md#ringkasan-tiga-sesi-mlbb).
- Pemulihan setelan game yang ditolak bisa dicoba lagi. Jika proteksi tidak terkonfirmasi, optimasi sementara dilepas.
  Mode XArena tidak terbaca memakai bawaan. Respons sentuhan mengikuti perubahan pada siklus berikutnya.
- **Gaming**: dorongan CPU/GPU mengikuti sinyal batas panas XOS dan kernel. Setelah lima detik stabil, modul
  melihat kebutuhan game sebelum memacu CPU lagi. Riwayat membedakan penurunan target FPS, permintaan batas layar
  dan batas CPU/GPU. Log merekam keputusan TranUSF dan mode layar pada saat perubahan bila terbaca.
- **Performa XOS untuk MLBB** (opsional, perlu restart): izinkan XOS memilih profil Performa yang sudah ada
  di ROM untuk Mobile Legends. Mode lain memakai aturan game umum. Cek hasil pemuatan di **Gaming → Mesin gaming**.
  Perbaikan: pilihan aktif tidak lagi terlewat saat KernelSU menjalankan skrip boot dengan BusyBox.
  Jika mode termal XOS tertinggal di 0, APK RS4 1.2.3 bisa meminta pembacaan ulang tanpa mengganti mode.
  [Uji pertama setelah reboot](docs/TEKNIS.md#uji-sinkronisasi-mlbb) lulus: mode 0 → 2 dan profil Performa
  aktif pada detik ke-18 tanpa membuka ulang MLBB. [Satu boot lagi perlu diuji](https://github.com/Torrayz/rs4-xos-compat-pack/issues/11).
- **Pengisian**: ketika FPS sudah cukup, CPU bisa kembali dinamis saat dicas. Penyiapan aplikasi otomatis menunggu
  arus cas mereda dan papan dingin. Doctor menampilkan mode cas dan tegangan adaptor saat tersedia.
- WebUI membedakan skala tersimpan dan mode terpilih, menghitung pekerja widget terpisah, dan menunggu data halaman
  sesuai urutan.
- **APK RS4 1.2.3** mencatat kegagalan membuka manager dan permintaan sinkronisasi tanpa izin tambahan.
  Pembaruan APK tidak mencopot aplikasi saat tanda tangan berbeda.

## v3.4 (pengujian)

- **Gaming → Respons sentuhan**: Otomatis, Ringan, Cepat, dan Maks. Otomatis mempertahankan perilaku v3.3. Pilihan
  manual mengatur prioritas input game dan permintaan waktu bangun CPU di Seimbang dan Performa.
- **Beranda atau Tema → Log diagnostik**: lihat kejadian modul, WebUI, dan APK RS4 berdasarkan waktu. Bisa menyaring
  masalah, menyalin hasil, dan menghapus log tanpa menghapus riwayat match.
- Log membedakan **Info**, **Berhasil**, **Peringatan**, dan **Gagal**. Salinan menyertakan milidetik. Jika log
  terkunci, pekerja melanjutkan tugasnya dan sebisa mungkin menandai catatan yang terlewat.
- Bypass membedakan sakelar XArena OFF, charger terputus, perubahan driver, dan pelepasan oleh pengaman RS4.
  Hasil jeda diperiksa lewat arus baterai. SmartPanel menampilkan beban CPU sebelum dan sesudah permintaan.
- **APK RS4 1.1** mencatat kegagalan dan lokasi crash. Tekan lama ikonnya → **Log APK RS4** untuk membaca catatan
  aplikasi meskipun dashboard gagal dibuka.
- Jika kernel menolak permintaan waktu bangun, pekerja gaming tetap berjalan dan mencatat peringatan.

## v3.3

**Baru**

- Widget beranda dalam tiga ukuran yang bisa ditarik: baterai, suhu, RAM, match terakhir, dan tombol overlay, kunci panel,
  bypass, serta tutup aplikasi latar. Latarnya kaca buram dari wallpapermu, dan warnanya ikut palet.
- Pasang dan hapus dari WebUI, halaman **Tema**. Bawaannya tidak terpasang, dan yang tidak memasangnya tidak mendapat proses
  tambahan.
- Ketuk widget untuk membuka dashboard langsung di halaman yang disentuh. Ikon RS4 di laci aplikasi juga membukanya.
- Sisa waktu baterai dari rata-rata pemakaianmu sendiri, dan sisa waktu main dari match terakhir.

**Diperbaiki**

- WebUI terbuka kosong dan manager macet. Perintah yang menutup halaman kadang berputar tanpa akhir dan memakai satu inti CPU
  sampai dihentikan. Ini ada di v3.2, jadi pembaruan disarankan.
- Manager masih bisa crash kalau WebUI ditutup tanpa disentuh atau tepat setelah pindah halaman. Perbaikan di v3.2 belum
  menutup semua celahnya. Sekarang pembacaan tidak lagi lewat manager: 66 penutupan tanpa crash, sebelumnya 5 dari 24.
- Tombol kembali menutup lembar yang sedang terbuka lebih dulu.
- Tulisan "Yang baru di v3.1" yang tertinggal di v3.2.

## v3.2

**Baru**

- Panel overlay dirancang ulang. Luasnya turun hampir separuh, dengan tiga halaman: FPS, Kondisi, dan Alat. Pindah
  dengan mengetuk atau menggeser. Halaman terakhir diingat selama game terbuka.
- Anti salah sentuh yang sampai ke chip layar saat HP mendatar. Fitur serupa di XArena berhenti di driver, jadi tidak
  berpengaruh di RS4. Bawaannya mati.
- Ukuran overlay bisa diganti dari dalam game.
- [Daftar fitur XArena](docs/XARENA.md) yang benar-benar jalan di RS4, dan yang tidak.

**Berubah**

- Mode, bypass, jangan ganggu, dan pembersihan memori tidak lagi ada di panel overlay, karena sudah ada di XArena. Mode yang
  sedang aktif tetap terlihat.
- Grafik FPS dimulai dari setengah target, jadi penurunan lebih mudah terlihat.
- Overlay hanya membaca sensor yang sedang ditampilkan.

**Diperbaiki**

- Manager tidak lagi crash beberapa detik setelah WebUI ditutup. Di v3.1 itu terjadi di 4 dari 6 cara menutup yang diuji,
  sekarang tidak sama sekali.

## v3.1

**Baru**

- Kunci panel notifikasi saat main. Usapan tak sengaja tidak membuka apa pun. Usap 2, 3, atau 4 kali beruntun untuk
  membukanya, lalu terkunci lagi setelah panel ditutup.
- Semua game diperlakukan sama. Jalur khusus MLBB dihapus. Thread dipilih dari mesin gamenya, atau dari CPU yang paling
  sibuk kalau mesinnya tidak dikenal. Game berbasis tampilan Android biasa juga ikut.
- Saran dari match terakhir, dengan perbandingan sebelum dan sesudah perubahan.
- Ping dan sisa waktu main di overlay, serta peringatan baterai 15, 10, 5% dan suhu.
- Utamakan data untuk game. Bawaannya mati karena pesan masuk bisa terlambat.
- Pengaman boot. Dua boot gagal berturut-turut mematikan modul sebelum melakukan apa pun.
- Nama game baru diambil dari aplikasinya sendiri.
- WebUI lebih cepat. Beranda lengkap dalam 0,6 detik, sebelumnya 1,6 detik. Halaman Gaming 0,5 detik, sebelumnya 1,06 detik.

**Diperbaiki**

- Resolusi hanya bisa dipasang ke game, dan semua game kembali ke resolusi asli saat modul dicopot.
- Jangan ganggu dan hemat data dikembalikan juga kalau HP mati mendadak di tengah game.
- Permukaan game yang berganti, misalnya setelah video, tidak lagi memutus sesi.
- Di ROM lain, layanan TranCharge tetap dinyalakan seperti biasa.
- Riwayat menyimpan 30 match, sebelumnya 10.

## v3.0

- Overlay FPS di setiap game: tepi, mini, dan panel lengkap.
- WebUI baru dengan lima halaman, halaman Kontrol, dan 16 palet.
- Resolusi game, Wi-Fi latensi rendah, dan jangan ganggu selama main.

## v2.5

- Aplikasi yang terlewat dikompilasi saat HP dicas dan layarnya mati.

## v2.4

- Boot dua kali dan boot image yang ditolak ART diperbaiki. Waktu menyala turun dari sekitar 155 menjadi 41 detik.

## v2.3

- Pelacak RAM kernel dari pabrik dimatikan lewat modul kernel kecil, tanpa flash.

## v2.0 sampai v2.2

- Semua game dikenali, cadangan RAM selama main, penyebab patah, fokus CPU ke game, dan voice changer yang lebih cepat.

## v1.0 sampai v1.9

- Penggabungan enam modul terpisah: NFC, TranCharge, batas pengisian, voice changer, mode performa, dan bypass charging.
  Ditambah mode XArena, monitor, governor harian, dan riwayat match.

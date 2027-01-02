'use strict';

// Only the selected guide becomes DOM. No network, device reads or settings.
function installGuides() {
  const guides = {
    'Sesuaikan overlay': [
      'Saat main, ketuk angka FPS. Di Tampil, atur ukuran, kepekatan latar, interval, peringatan dan apakah overlay ikut terekam.',
      'Mini|Pilih sampai empat info sesuai urutan ketuk, lalu pilih Lihat mini. Saat penuh, lepas satu dulu. FPS selalu tampil.',
      'Pembaruan|1 detik lebih cepat melihat perubahan. 2 atau 3 detik mengurangi kerja pembaruan.',
      'Peringatan|Pesan singkat saat daya rendah atau baterai panas. Mode rekaman menentukan apakah overlay ikut terlihat di tangkapan layar.',
      'Posisi awal|Mengembalikan letak panel jika sulit dijangkau.',
    ],
    'RS4 Doctor': [
      'Pilih satu tab untuk memeriksa HP. Ketuk panah untuk mengambil data terbaru.',
      'Kondisi|Menilai suhu, arus, ruang tersedia dan layanan modul. Saran suhu hanya petunjuk, bukan batas keamanan sistem.',
      'SIM|Bedakan SIM internet dan layanan telepon IMS. 4G saja bisa menghalangi panggilan jika suara 4G belum terdaftar.',
      'Tidur|Membandingkan lama CPU tertidur dengan seluruh waktu layar mati saat memakai baterai. Musik dan hotspot dapat mengurangi waktu tidur.',
      'Game|Lihat FPS saat target tertinggi, jeda frame, tren suhu papan dan perbandingan jaringan. Aplikasi yang berulang kali sibuk saat FPS turun belum tentu penyebabnya.',
      'Kesehatan|Cek mingguan menunggu layar mati, HP dingin, dicas, tanpa game atau jeda pengisian. Tekan Periksa sekarang di luar game saat jeda tidak aktif. Hasil manual disimpan terpisah.',
    ],
    'Log diagnostik': [
      'Catatan ada di HP. Pilih Masalah untuk melihat peringatan dan kegagalan, atau Semua untuk mencari pemulihannya.',
      'Salin tampilan|Menyalin catatan yang sedang terlihat sesuai filter. Periksa isinya sebelum dibagikan.',
      'Hapus semua|Menghapus log dari modul, APK RS4 dan WebUI. Riwayat game tetap tersedia.',
    ],
    Beranda: [
      'Lihat kondisi HP sekarang. Ketuk tanda tanya di samping judul untuk mengenal setiap bagian.',
      'Baterai|Watt dan mA menunjukkan daya dan arus di baterai, bukan angka di kepala charger. Statistik memakai catatan Android. Batas membuka pengaturan pengisian XOS.',
      'Papan dan chip|Papan adalah suhu di dalam bodi. Chip bisa lebih panas dan cepat berubah. Ketuk Main untuk melihat kesiapan sebelum bermain.',
      'Match terakhir|Ketuk untuk membaca grafik, FPS dan catatan selama game. Geser halaman ke samping untuk berpindah tab.',
    ],
    'Kontrol cepat': [
      'Ketuk satu kali untuk mengganti pilihan. Tombol berwarna berarti pilihan menyala.',
      'Overlay FPS|Menampilkan angka saat game dibuka. Atur ukuran dan informasi di Gaming.',
      'Bypass|Mengikuti sakelar di XArena. Nyala belum tentu berarti baterai sedang dijeda. Lihat Jeda pengisian di bawah Layanan modul.',
      'Senyap dan Hemat|Senyap mengikuti aturan Jangan Ganggu Android. Hemat membatasi kerja latar dan bisa mengurangi performa.',
      'Mode gelap dan Wi-Fi game|Mode gelap berlaku di Android. Wi-Fi game mengurangi penghematan daya Wi-Fi saat bermain.',
      'Bersihkan|Menutup aplikasi latar yang menganggur. Gunakan saat RAM sempit saja agar aplikasi tidak sering mulai dari awal.',
    ],
    'Asisten RS4': [
      'Ketuk RS4 Doctor lalu pilih satu pemeriksaan. SIM dan Tidur hanya dibaca saat tab itu dibuka.',
      'Baterai turun saat dicas|Buka Kondisi untuk melihat arus dan suhu. Peringatan muncul setelah beberapa sampel, saat charger terhubung dan pengisian tidak dijeda.',
      'Pemulihan cas|Bila sambung ulang teramati, bandingkan nilai tengah dari tiga sampel arus baterai di tiap sisi. Jeda driver, suhu dan batas cas bisa memengaruhi arus.',
      'Game|Bandingkan hingga lima match dengan kondisi sebanding. Perkiraan suhu memakai akhir sesi sebelumnya, bukan suhu HP sekarang.',
      'Kesehatan|Paling sering sekali per 7 hari, maksimal 12 ringkasan mingguan di HP. Data yang kurang ditandai. Status Good bukan persentase kesehatan baterai.',
    ],
    'Layanan modul': [
      'Lihat komponen yang berhasil terhubung. Jika ada yang belum siap, buka Log diagnostik → Masalah untuk melihat alasannya.',
      'TranCharge, NFC dan suara|Tersedia berarti layanan atau model terdeteksi. Daya pengisian sebenarnya tergantung adaptor, suhu dan kapasitas baterai.',
      'Mesin gaming dan bypass|Siaga itu normal saat tidak ada game. Periksa Jeda pengisian untuk mengetahui respons driver.',
      'Pemulihan|Bila mesin gaming atau pekerja widget berhenti, RS4 bisa mencoba memulihkannya saat HP siaga. Maksimal tiga percobaan tiap pekerja per boot. Cek hasil verifikasi di Log diagnostik.',
      'Boot dan kernel|Pengaman boot mengawasi kegagalan saat HP menyala. Detail penghemat kernel ada di Kontrol.',
    ],
    Gaming: [
      'Pengaturan otomatis bekerja saat game berada di depan. Mode utama dipilih dari XArena di dalam game.',
      'Overlay FPS|Ketuk angka FPS. Alat mengatur sentuhan, jaringan dan kunci panel. Tampil dan Mini mengubah overlay tanpa keluar game.',
      'Beban|Pembaruan 1 detik lebih responsif. Pakai 2–3 detik jika cukup melihat tren. Coba di layar hanya sementara.',
      'Kunci panel|Cegah notifikasi terbuka saat main. Usap beruntun dari sisi atas sesuai jumlah pilihan. Kunci dilepas saat game ditutup.',
    ],
    'Darurat? Buka dengan usapan beruntun': [
      'Usap dari atas berulang dalam 2,5 detik. Sisi kiri membuka notifikasi, kanan pusat kontrol.',
      '2, 3 atau 4 kali|Dua lebih mudah dibuka. Empat lebih tahan salah usap. Mulai dengan tiga kali.',
    ],
    'Respons sentuhan': [
      'Mengatur prioritas pemrosesan sentuhan game dan seberapa cepat CPU diminta bangun. Sensitivitas serta laju panel tetap.',
      'Otomatis|Ringan saat Seimbang, Maks saat Performa. Pilihan ini cocok untuk memulai.',
      'Ringan · Cepat · Maks|Permintaan bangun CPU 1.050, 350 atau 150 µs. Angka lebih kecil bisa lebih boros dan bukan ukuran latensi layar.',
      'Hemat Daya|Mengikuti bawaan. Setelah keluar game, permintaan khusus dilepas.',
    ],
    'Saran dari match terakhir': [
      'RS4 mencari petunjuk dari FPS, panas, beban GPU dan jaringan. Saran tidak mengubah pilihan sampai kamu menekan tombolnya.',
      'Cara membandingkan|Ubah satu hal saja. Mainkan game yang sama minimal tiga menit. Samakan mode, target FPS, respons sentuhan dan kondisi daya.',
      'Daya campuran|Saat charger dicabut atau dipasang, skor performa tetap bisa muncul. RS4 melewati perbandingan setelan dan prediksi suhu untuk sesi itu.',
      'Adaptive|Minimal dua match per setelan. RS4 menahan saran bila hasilnya tumpang tindih. Baca perubahan sebelum menyetujui. Kembalikan pilihan sebelumnya di Gaming.',
    ],
    'Mode XArena': [
      'Tombol di sini hanya untuk membandingkan. Ganti mode dari panel XArena saat bermain.',
      'Hemat|Mengikuti sistem untuk menghemat baterai.',
      'Seimbang|CPU dinamis. Coba ini dulu untuk sesi panjang.',
      'Performa|Mengutamakan game saat menggambar frame. Lebih panas dan lebih boros. Batas perlindungan tetap berlaku.',
      'Saat panas|RS4 melepas dorongan CPU dan GPU saat XOS atau kernel membatasi. Setelah 5 detik stabil, bantuan kembali bila FPS kurang. XOS menentukan kapan layar boleh kembali ke 120 Hz.',
      'Saat dicas|Jika FPS sudah dekat target selama tiga sampel, CPU mengikuti beban supaya tidak menambah panas. Ini tidak mengubah mode cas atau sakelar bypass.',
    ],
    'Resolusi game': [
      'Mengatur jumlah piksel yang diminta dari game. Layar utama tetap pada ukuran aslinya.',
      'Asli sampai 60%|Angka lebih kecil meringankan GPU tetapi gambar lebih lembut. Persentase menunjukkan skala sisi, bukan target FPS.',
      'Saran|Mulai dari Asli. Bila GPU sering penuh, coba satu tingkat lebih rendah lalu buka ulang game. Pilihan Android belum membuktikan ukuran gambar di dalam game.',
    ],
    'Renderer per game': [
      'Pilihan ini berlaku untuk OpenGL ES setelah proses game dibuka ulang. Atur dari aplikasi RS4 sebelum bermain.',
      'Bawaan|Ikuti pilihan Android. Pilih ini lagi bila game sulit dibuka atau gambar bermasalah.',
      'GLES Mali|Kirim gambar OpenGL ES langsung ke driver Mali. Hasilnya bisa sama dengan Bawaan.',
      'ANGLE|Terjemahkan OpenGL ES lewat Vulkan. FPS bisa naik atau turun. Vulkan asli hanya bisa dipilih bila gamenya menyediakan opsi itu.',
      'Jejak GPU Android|Catatan penggunaan oleh aplikasi, bisa mencakup beberapa sesi. Tombol terpilih menunjukkan setelan tersimpan, bukan bukti renderer yang sedang dipakai.',
      'Membandingkan|Tutup game sepenuhnya, buka lagi dan coba adegan yang sama. Pertahankan resolusi dan mode XArena. Saran setelan dimulai dari sesi baru.',
    ],
    'Otomatis saat main': [
      'Pilihan ini menyertai sesi bermain. Pilih yang memang kamu perlukan.',
      'Kenali semua game|Mencari game yang belum masuk daftar XArena.',
      'Wi-Fi latensi rendah|Mengurangi waktu tunggu Wi-Fi dengan biaya tambahan baterai. Tidak berpengaruh pada data seluler.',
      'Utamakan data|Membatasi data latar pada jaringan berkuota. Pesan bisa terlambat. SIM internet tidak berganti.',
      'Jangan ganggu|Memakai aturan prioritas Android sampai game ditutup.',
      'Anti salah sentuh|Menolak sentuhan telapak di pinggir saat mendatar. Matikan bila tombol tepi sulit disentuh.',
      'Batas panas|Profil MediaTek menaikkan target minimum chip, ambang papan dan beberapa peringatan suhu bodi Android. Batas cas tetap diatur ponsel. Matikan untuk memakai profil MediaTek bawaan.',
      'Performa XOS untuk MLBB|Pilihan terpisah, khusus Mobile Legends. Saat XOS membaca mode Performa, profil bawaannya meminta pembatas layar di suhu papan 54 °C. Mode lain tetap memakai aturan game 52 °C. HP bisa lebih panas dan lebih boros. FPS juga tergantung beban game.',
      'Setelah mengubah pilihan MLBB|Restart HP, lalu buka Mesin gaming untuk memeriksa aturan yang dimuat XOS. Untuk kembali ke aturan semula, matikan pilihan dan restart lagi.',
      'Aplikasi latar dan suara|Pembersihan dilakukan sekali setelah game mulai. Mode suara cepat mengurangi jeda pengubah suara.',
    ],
    'Riwayat match': [
      'Ketuk match untuk melihat grafik. FPS rata-rata bisa terlihat bagus walau sesekali tersendat.',
      'Di bawah target|Makin kecil makin stabil. Lobi, loading dan batas dari game juga bisa menurunkan angka.',
      'Target dan batas panas|60 dari target 60 dihitung lancar walau sebelumnya target 120. Lihat perubahan target, permintaan batas layar XOS dan batas CPU/GPU secara terpisah.',
      'Jaringan|P50 adalah nilai tengah waktu bolak-balik TCP. Selisih P90 dan P50 memberi gambaran variasinya. Angka ini berbeda dari ping di dalam game. SIM tetap kamu pilih sendiri.',
      'Skor dan irama|FPS, 1% terendah, jeda ≥50 ms dan suhu bernilai hingga 90 poin. Konsumsi baterai menyumbang hingga 10 poin hanya bila seluruh sesi tanpa charger dan arus cukup terukur.',
      'Charger dan jeda|Hitungan menunjukkan sampel, bukan jumlah cabut-pasang. Arus saat kabel lepas hanya mewakili bagian itu. Permintaan jeda belum membuktikan bypass aktif.',
    ],
    'Fitur XArena': [
      'Periksa apa yang dilakukan modul saat game berjalan. Buka Aktivitas terakhir untuk melihat alasan bypass dilepas atau mode berubah.',
      'Bypass|Bisa menjeda pengisian ketika main dengan adaptor minimal 18 W, baterai minimal 20% dan suhu yang sesuai. Sakelar tetap pilihanmu.',
      'Mesin gaming|Membaca mode XArena, mengatur prioritas dan memulihkan setelan saat keluar.',
      'Pengubah suara|Memeriksa model suara XOS. Coba lagi hanya diperlukan jika model belum terpasang.',
    ],
    Kontrol: [
      'Profil cepat mengubah tiga setelan bersama: refresh rate, animasi, dan penghemat baterai.',
      'Irit|60 Hz dan hemat daya. Cocok ketika jauh dari charger.',
      'Seimbang|Refresh otomatis, animasi 1× dan penghemat mati. Governor pilihanmu tetap dipakai.',
      'Gesit|120 Hz dan animasi 0,5×. Tampilan terasa lebih cepat, baterai bisa lebih boros.',
    ],
    Layar: ['Atur gerak, warna dan transisi secara terpisah. Ketuk tanda tanya tiap pilihan untuk contoh penggunaannya.'],
    'Refresh rate': ['Berapa kali layar diperbarui per detik. 120 Hz membuat guliran lebih halus, tetapi bisa memakai daya lebih banyak.',
      'Otomatis|Biarkan XOS menyesuaikan. 60 Hz lebih hemat, 90 Hz kompromi. Layar 120 Hz tidak menjamin game berjalan 120 FPS.'],
    Warna: ['Mengubah kekuatan warna di seluruh layar, bukan isi berkas foto.',
      'Abu hingga Ekstra|Abu menghilangkan warna. Asli untuk melihat foto secara wajar. Cerah, Vivid dan Ekstra membuat warna makin pekat.'],
    'Kecepatan animasi': ['Menentukan durasi perpindahan jendela, bukan kecepatan prosesor.',
      'Mati sampai 1×|Mati langsung berpindah, 0,5× setengah waktu normal, 0,75× sedikit cepat, 1× bawaan Android.'],
    'CPU harian': [
      'Governor mengatur kapan prosesor mempercepat atau memperlambat kerja. Inti 0–5 lebih hemat, 6–7 lebih kencang.',
      'Pilihan harian|Bawaan sistem mengikuti kernel. schedutil menyesuaikan beban. Pilihan yang tersedia tergantung kernel.',
      'Saran|Hindari performance untuk pemakaian sepanjang hari. Frekuensi tinggi terus bisa membuat panas dan boros.',
    ],
    Jaringan: [
      'DNS membantu mencari alamat situs. Pemindaian Wi-Fi membantu lokasi. Keduanya berbeda dari pemilihan SIM.',
      'Pindai Wi-Fi di latar|Tetap mencari jaringan sekitar walau Wi-Fi mati. Bisa dimatikan untuk sedikit menghemat daya jika akurasi lokasi tidak terganggu.',
      'Internet hidup tapi telepon gagal?|Buka Beranda → RS4 Doctor → SIM untuk melihat status panggilan 4G.',
    ],
    'DNS pribadi': [
      'DNS ibarat buku alamat internet. DNS pribadi bisa mengenkripsi pencarian alamat. Ini tidak menjamin ping game lebih rendah.',
      'Otomatis dan Mati|Otomatis mencoba koneksi aman bila tersedia. Mati menonaktifkan DNS pribadi Android.',
      'AdGuard|Menyaring sebagian domain iklan. Beberapa situs atau aplikasi bisa kehilangan fitur.',
      'Cloudflare dan Google|Alternatif DNS terenkripsi. Jika situs sulit dibuka, coba Otomatis.',
    ],
    Otomasi: [
      'Kedua pilihan bersifat opsional. Tidak ada alarm atau pemeriksa baru yang terus menyala.',
      'Hemat di 15%|Saat baterai rendah dan tidak sedang main atau dicas, RS4 meminta Hemat Daya sekali. Jika kamu mematikannya, RS4 menunggu siklus pengisian selanjutnya.',
      'Tema malam|Saat membuka RS4 pukul 19.00 sampai sebelum 06.00, Terang atau Sistem menjadi Gelap. Hitam tetap Hitam. Android dan game tidak ikut berubah.',
    ],
    'Memori dan penyimpanan': [
      'RAM adalah tempat kerja sementara. Penyimpanan internal menyimpan game, foto dan berkas. Ketuk ? pada masing-masing pengaturan untuk membandingkan pilihannya.',
      'Tutup aplikasi latar|Hanya yang menganggur. Membuka ulang aplikasi juga memerlukan daya.',
      'Bersihkan cache|Menghapus berkas sementara. Beberapa aplikasi harus mengunduh ulang; hindari saat kuota menipis.',
      'Siapkan aplikasi|Mengompilasi aplikasi yang belum siap. Bisa membuat HP hangat selama beberapa menit.',
      'TRIM|Memberi tahu chip penyimpanan blok yang sudah kosong. Tidak menambah kapasitas dan tidak perlu sering dijalankan.',
    ],
    'Pemakaian ZRAM': [
      'Seperti kantong vakum untuk RAM. Data yang jarang dipakai dipadatkan di RAM, lalu dibuka lagi saat dibutuhkan.',
      'Rendah · 60|Sistem cenderung lebih jarang memadatkan data. Saat RAM sempit, lebih banyak data lain mungkin perlu dimuat ulang.',
      'Bawaan · 100|Pilihan awal yang seimbang untuk RS4, termasuk saat bermain.',
      'Tinggi · 160|Lebih mengutamakan pemadatan. Bisa membantu saat banyak aplikasi terbuka, tetapi CPU juga bekerja untuk memadatkan dan membuka data.',
      'Ingat|Angka ini bobot pilihan sistem, bukan persen atau ukuran RAM. Lihat hasil pemadatan di Monitor → Memori.',
    ],
    'Penjadwal penyimpanan': [
      'Saat game membaca peta dan aplikasi lain menyimpan unduhan, penjadwal mengatur siapa yang dilayani lebih dulu.',
      'mq-deadline|Membatasi waktu menunggu dalam antrean. Pilihan awal yang seimbang.',
      'kyber|Mengatur jumlah permintaan serentak untuk menjaga waktu respons.',
      'adios|Menyesuaikan urutan berdasarkan waktu yang dibutuhkan penyimpanan.',
      'bfq|Membagi jatah akses di antara proses yang bersaing.',
      'ssg|Membatasi satu kelompok proses agar tidak memenuhi antrean.',
      'none|Penjadwalan tambahan minimal. Pengendali penyimpanan tetap bekerja.',
      'Saran|Jika sudah lancar, biarkan mq-deadline. Mengganti penjadwal tidak otomatis menaikkan FPS.',
    ],
    'Kernel dan Android': [
      'Fitur lanjutan agar pekerjaan sistem lebih ringan. Jika HP sudah stabil, pertahankan pilihan sekarang.',
      'Ringankan kernel|Mengurangi kerja pelacak alokasi memori pada kernel yang didukung.',
      'Kode Android siap pakai|Menyiapkan kode sistem agar tidak perlu dibangun ulang setiap kali menyala.',
      'Siapkan aplikasi otomatis|Menyiapkan kode aplikasi saat kondisi memungkinkan. Pekerjaan ini sementara tetapi dapat memakai CPU.',
    ],
    'Menu daya': [
      'Simpan pekerjaan terlebih dahulu.',
      'Restart dan Matikan|Menutup aplikasi dan menyalakan ulang atau mematikan HP.',
      'SystemUI|Memuat ulang bilah status dan navigasi, bukan seluruh HP.',
      'Recovery dan Fastboot|Mode khusus perawatan sistem. Untuk gangguan biasa cukup gunakan Restart.',
    ],
    Monitor: [
      'Grafik diperbarui selama halaman Monitor dibuka. Pilih Beban, Suhu atau Daya.',
      'Interval|2 detik untuk melihat perubahan cepat, 15 detik lebih ringan. Manual berhenti membaca berulang, ketuk panah untuk memperbarui.',
      'Daya|Nilai di baterai termasuk konsumsi HP. Ini bukan pengukuran daya adaptor di stopkontak.',
    ],
    'Inti CPU': ['Batang menunjukkan persentase kerja tiap inti selama interval terakhir. Frekuensi tinggi saja belum berarti CPU penuh.', 'Inti kecil dan besar|Inti 0–5 untuk efisiensi, 6–7 untuk beban berat. Sesekali menyentuh 100% itu wajar.'],
    Suhu: ['Chip bisa cepat naik saat bermain. Papan dan baterai biasanya memanas lebih lambat dan lebih dekat dengan rasa panas di tangan.', 'Saran|Jika suhu terus naik, turunkan kecerahan, istirahatkan game dan beri ruang udara. Cek tren match di RS4 Doctor.'],
    Memori: ['RAM dipakai termasuk data yang dapat dibersihkan Android. RAM kosong sebanyak mungkin bukan tujuan utama.', 'ZRAM|Data sebelum dipadatkan dibandingkan dengan ruang terpakai setelah pemadatan. Angka ini berubah terus.', 'Penyimpanan|Berkas permanen dan aplikasi. Sisakan ruang untuk update dan cache game.'],
    'Aplikasi tersibuk': ['Periksa mengambil sampel CPU selama dua detik, hanya saat diminta. 100% berarti satu inti penuh, beberapa inti bisa lebih dari 100%.', 'Hentikan|Menghentikan paksa aplikasi sampai dibuka lagi. Hindari untuk aplikasi pesan, musik, unduhan dan Termux yang sedang bekerja.'],
    'Sesi baterai': ['Ketuk Mulai, pakai HP seperti biasa, lalu akhiri sesi untuk membandingkan persentase dan suhu.', 'Tanpa pemantau|RS4 hanya menyimpan titik awal dan akhir. Halaman boleh ditutup. Sesi hilang setelah restart HP.'],
    Perangkat: ['Waktu menyala mencakup tidur nyenyak sejak restart. Saat tidur nyenyak, prosesor utama beristirahat.', 'Arus|Positif saat energi masuk ke baterai, negatif saat dipakai. Saat bypass aktif arus bisa mendekati nol.'],
    Tema: ['Ketuk palet untuk mengubah warna RS4 dan aksen overlay FPS. Pilih Bebas untuk mencampur dua warna dan kepekatannya sendiri.', 'Tampilan|Mode mengatur terang atau gelap, Latar mengatur corak. Pilihan disimpan di HP.'],
    Mode: ['Sistem mengikuti Android. Terang dan Gelap menetapkan tampilan RS4. Hitam memakai latar hitam pekat.', 'Otomasi|Jika Tema malam aktif, pilihan terang bisa digantikan sementara saat membuka RS4 malam hari.'],
    Latar: ['Aurora memakai semburat warna, Kisi menambahkan garis halus, Polos hanya warna dasar. Pilih Polos jika ingin tampilan paling sederhana.'],
    'Widget beranda': ['Pilih Lengkap, Ringkas atau Ramping lalu Pasang. Ketuk kartu di layar utama untuk membuka halaman terkait.', 'Hapus|Menghapus aplikasi pendamping juga menghilangkan semua widget RS4 dari layar utama.'],
    'Latar kartu': ['Kaca menggunakan potongan wallpaper yang diburamkan. Pekat memakai latar solid, lebih mudah dibaca pada wallpaper ramai.'],
    Modul: ['Log diagnostik mencatat tindakan dan masalah. Pilih Masalah untuk peringatan dan kegagalan, Semua untuk melihat pemulihan.', 'Pemakaian RAM|Mengukur bagian RAM tiap pekerja saat diminta. Aplikasi RS4 dan game tidak dihitung sebagai pekerja modul.'],
  };
  const show = key => {
    const [intro, ...rows] = guides[key];
    const content = node('div', undefined, 'manual');
    content.append(node('p', intro));
    for (const row of rows) {
      const [label, text] = row.split('|');
      content.append(node('b', label), node('p', text));
    }
    openSheet(key, [content]);
  };
  el('pageHelp').onclick = () => show(pages[page]);
  for (const title of all('.page > h2, .page .field > b, #tuneTitle, #doctorTitle, #logTitle')) {
    const key = title.textContent.trim();
    if (!Object.hasOwn(guides, key)) continue;
    const button = el('pageHelp').cloneNode(true);
    button.removeAttribute('id');
    button.setAttribute('aria-label', `Tentang ${key}`);
    button.onclick = () => show(key);
    title.classList.add('guided');
    title.append(button);
  }
}

# Perubahan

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

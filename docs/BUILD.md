# Membangun dan menguji

Semuanya bisa dikerjakan di HP lewat Termux. Tidak ada langkah yang butuh PC.

## Modul

```sh
pkg install git zip unzip
bash build.sh
```

Hasilnya ada di `out/`: ZIP modul dan `SHA256SUMS`. Tanggal, urutan, dan izin berkas dikunci, jadi sumber yang sama selalu
menghasilkan ZIP yang sama. Bandingkan dengan `SHA256SUMS` di halaman rilis. `build.sh` berhenti kalau sumber overlay atau
widget lebih baru dari hasil kompilasinya, atau kalau versi dan kode versi paket tidak cocok dengan metadata build.

Manager membaca `update.json` langsung dari `main`. Selama pengembangan, taruh metadata versi berikutnya di
`update.next.json`. Jika berkas itu ada, `build.sh` memeriksanya sebagai pengganti `update.json`. Setelah ZIP dan
`SHA256SUMS` tersedia di halaman rilis dan tautan ZIP terverifikasi, jalankan `mv update.next.json update.json`,
perbarui status di README dan changelog, lalu commit perubahan tersebut.

## Overlay

```sh
pkg install ecj dx
bash hud/build.sh
```

`hud/stubs` hanya berisi tanda tangan kelas tersembunyi Android untuk kompilasi dan tidak pernah ikut ke `hud.dex`.

## Widget

```sh
pkg install aapt ecj dx openssl-tool zip bun
bash widget/build.sh
```

Hasilnya `module/widget.apk`. Android hanya menerima pembaruan aplikasi yang ditandatangani kunci yang sama, jadi kuncinya
dibuat sekali di `~/.config/rs4-xos-compat-pack` dan tidak pernah masuk repo. Jika kuncinya berbeda atau APK lebih lama,
pembaruan berhenti dan aplikasi lama tetap ada. `widget/stubs` hanya untuk kompilasi.

## RS4 SmartPanel Lite (tambahan Vector opsional)

Dengan perkakas yang sama seperti widget, jalankan `bash panel/build.sh test` di RS4. Tes membaca tanda tangan metode
dari APK SmartPanel dan plugin Video asli tanpa menginisialisasi kelas vendor. Bridge Vector disimulasikan: tes
memeriksa batas proses dan UID, perbedaan `ENOENT` dengan jalur yang ada dan `ENOTDIR`, pembatasan log,
tipe jawaban untuk XArena dan pelepasan filter teks. Simulasi Video mencakup perubahan versi dan ukuran,
empat kombinasi ketersediaan aplikasi serta pembongkaran, pemuatan ulang dan rollback plugin.
`out/RS4-SmartPanel.apk` hanya berisi kelas add-on dan metadata. Kelas API Vector di `panel/stubs/` dan
kelas uji tidak dikemas. Kunci terpisah `panel.key.pem` disimpan di folder kunci yang sama dengan widget.
Lihat [pemasangan, uji dan penghapusan](XARENA.md#rs4-smartpanel) dan [pemeriksaan fitur](SMARTPANEL.md).
Sesudah reboot atau selesai main, dari direktori repo jalankan `su -c '/system/bin/sh -s' < panel/check.sh`.
Ini pemeriksaan sekali jalan, bukan bagian dari layanan boot.

## Profil panas

`module/rs4_game.conf` dan `rs4_lite.conf` dibuat ulang dari profil game vendor yang ada di HP, bukan disalin ke repo ini:

```sh
pkg install bun
bun tools/thermal-profile.js
```

## Modul kernel

Lihat [kernel/pageowner](../kernel/pageowner).

## Uji dengan data simulasi

Tes shell dan overlay berjalan tanpa root. `ui.js` memakai root untuk membaca perangkat dan menyimulasikan
perubahan dari WebUI.

```sh
bash tests/run.sh
```

| Berkas | Yang diuji |
| --- | --- |
| `settings.sh` | Semua kontrol, kunci panel, resolusi khusus game, dan pemulihan setelah HP mati mendadak |
| `games.sh` | Unity, Unreal, mesin tak dikenal, dan game Android biasa dikenali dan dibantu dengan cara yang sama |
| `turbo.sh` | Pengalihan CPU/GPU, pemulihan stabil, cas sambil main, RAM, voice changer, riwayat match, simulasi mode TranUSF tertinggal dan verifikasi profil MLBB |
| `xos.sh` | Rute Performa MLBB dan fallback, kesamaan tabel suhu, syarat boot dan pembacaan konfigurasi XOS. Tanpa mount |
| `smart.sh` | Pemisahan jalur SIM dan IMS, waktu tidur serta RAM pekerja |
| `standby.js` | Riwayat siaga sintetis: batas sesi, cas, reboot, jam berubah, jaringan utama, Doze dan durasi terjaga |
| `bridge.sh` | Bypass: arus, sakelar, charger, pengaman, kepemilikan XOS, pesan ganda, kegagalan dan hasil SmartPanel |
| `cpu.sh` | Pergantian governor dan pemulihannya, termasuk saat gagal di tengah |
| `boot.sh` | Pengaman boot: dua boot gagal mematikan modul, restart biasa tidak |
| `apps.sh`, `engine.sh`, `tracer.sh` | Penyiapan aplikasi, boot image, dan modul kernel |
| `card.sh` | Pekerja widget: kapan mengirim, kapan diam, permintaan yang ditolak, letak kartu, pemasangan aplikasi |
| `journal.sh` | Rotasi bersamaan, kunci tertahan, kegagalan tulis, pemisahan sumber, APK tidak menjawab, dan hapus log |
| `hud.sh` | Pembacaan sensor, ping, sisa waktu, peringatan, dan hitungan usapan |
| `ui.js` | Seluruh WebUI, tiga putaran. Membaca jawaban asli HP lewat root, semua penulisan disimulasikan |

## Riwayat siaga

Untuk [#14](https://github.com/Torrayz/rs4-xos-compat-pack/issues/14), biarkan layar mati tanpa kabel
selama sekitar tiga jam atau lebih. Setelah layar dinyalakan lagi dan tidak ada game, jalankan dari Termux
di direktori repo. Tes pertama hanya memakai data contoh. Perintah kedua membaca riwayat Android sekali:

```sh
bun tests/standby.js
su -c 'nice -n 13 taskset 0f dumpsys -t 45 batterystats -c --history' |
    nice -n 14 taskset 30 bun --smol tools/standby.js
```

Yang keluar hanya ringkasan sesi utuh minimal satu jam dalam riwayat yang masih tersedia. Jangan unggah
keluaran mentah `dumpsys`. Alat ini di luar ZIP modul dan tidak perlu berjalan saat layar mati.

Bandingkan dua sesi atau lebih dengan lokasi, suhu awal, level baterai, penghemat dan kondisi SIM
yang mirip. Untuk membandingkan jaringan, pastikan **jaringan utama** tercatat seluler di satu sesi
dan Wi-Fi stabil di sesi lain. Biarkan pilihan SIM data tetap manual. Pisahkan sesi dengan jaringan
bercampur atau tidak diketahui. Lihat [cara membaca angka siaga](TEKNIS.md#siaga-saat-layar-mati).

## Uji di HP sungguhan

Untuk [#11](https://github.com/Torrayz/rs4-xos-compat-pack/issues/11), ulangi pada dua boot dengan
**Performa XOS untuk MLBB** aktif, APK RS4 1.2.3 terpasang dan Performa sudah tersimpan. Catat mode
fungsi TranUSF sebelum masuk. Buka MLBB pertama kali selama sekitar satu menit layar penuh tanpa mengganti
mode. Saat mode tertinggal, cocokkan satu permintaan di log modul dengan satu pengiriman di log APK, lalu
periksa [mode **dan** profil](PANDUAN.md#otomatis-saat-main) pada sampel susulan. Jika sejak awal sudah
sesuai, tidak perlu pengiriman; itu bukan uji pemulihan 0 → 2. Bandingkan dengan Seimbang, Hemat,
XArena nonaktif, APK tidak terpasang serta pemetaan nonaktif. Periksa pelepasan saat keluar. Tidak perlu
memanaskan HP.

Perlu root, layar menyala, dan tidak ada game yang berjalan. Tiga yang pertama berlangsung di layar virtual yang tidak terlihat.

```sh
mkdir -p ~/uji
bash hud/build.sh test ~/uji
su -c "sh tests/screen.sh $HOME/uji"
su -c "sh tests/webui.sh $HOME/uji"

pkg install aapt openssl-tool
bash tests/app.sh host ~/uji
su -c "sh tests/home.sh $PWD/module $HOME/uji"

bash tests/app.sh game ~/uji
su -c "sh tests/newgame.sh /data/adb/modules/rs4_compat_pack $HOME/uji"
su -c "sh tests/live.sh $HOME/uji"
```

- `screen.sh`: overlay sungguhan dengan sentuhan sungguhan, termasuk geser, lempar, tiga halaman panel, ganti ukuran, dan
  kunci usapan. Jangan sentuh layar selama uji ini berjalan.
- `home.sh`: aplikasi widget dan pekerjanya di beranda buatan sendiri. Empat kartu disentuh satu per satu, prosesnya dimatikan
  paksa, dan di luar beranda tidak boleh ada satu pun kiriman.
- `newgame.sh`: memasang game buatan sendiri dengan mesin yang namanya tidak dikenal siapa pun, lalu memastikan game itu
  mendapat prioritas, mode Performa, overlay, kunci panel, dan catatan riwayat. Mesin gaming lalu dimatikan paksa di tengah
  game, dan penjaganya harus mengembalikan semuanya. Setelah itu game dicopot lagi.
- `live.sh`: kunci panel terhadap panel notifikasi XOS yang asli, di layar HP selama sekitar 40 detik.
- `webui.sh`: halaman asli di manager asli, ditutup di sebelas momen, dengan dan tanpa disentuh. Manager tidak boleh crash
  dan tidak boleh ada pembacaan yang tertinggal.
- `start.sh`: kedua proses latar dari paket yang belum dipasang.

## Gambar dokumentasi

Gambar di `docs/preview` digambar oleh kode overlay, widget, dan WebUI yang asli dengan data contoh, untuk WebUI dari
`tools/demo-action.sh`:

```sh
mkdir -p ~/uji ~/gambar
bash hud/build.sh test ~/uji
su -c "sh tools/shots.sh $HOME/uji $HOME/gambar"
```

`bash widget/build.sh test ~/uji` menguji batas log, pemisah, format dan lokasi crash di APK tanpa membukanya.
Hasilnya juga memuat `local.rs4.widget.Gallery show` untuk membuat gambar widget.

## Memasang hasil build tanpa restart

Untuk pengembangan di HP yang modulnya sudah aktif:

```sh
su -c "sh tools/live-update.sh $PWD/out/RS4-XOS-Compatibility-Pack-v3.5.zip"
```

Versi lama disimpan, dan dikembalikan sendiri kalau mesin baru tidak mau berjalan. Bagian yang hanya dibaca saat boot
berlaku setelah restart berikutnya.

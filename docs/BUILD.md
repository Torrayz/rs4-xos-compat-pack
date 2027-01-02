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

Semua skrip `.sh` termasuk subfolder diperiksa dengan `sh -n` bila shell Android tersedia. Pustaka di
`module/gaming/`, `charging/`, `health/` dan `lib/` ikut dalam manifest dan dibaca dengan `.` tanpa proses baru.
Tulis pemuatan pustaka pada baris sendiri (`. "$dir/nama/fitur.sh"` atau `. ./nama/fitur.sh`) supaya
build bisa menunjukkan pemanggilnya jika berkas hilang.
Untuk WebUI, edit sumber di `module/webroot/`. Urutan berkas mengikuti `index.html`: letakkan potongan
`ui/nama-fitur.js` berurutan tepat sesudah `app.js`, diawali `'use strict';` dan satu baris kosong.
Build menyatukannya ke `app.js` di salinan sementara. Berkas hilang, ganda atau tidak terdaftar menggagalkan build.
Lihat [peta perbaikan](MAINTENANCE.md) untuk mengetahui fungsi mana yang menangani tiap fitur.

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

Tes shell dan overlay berjalan tanpa root. Jika Bun tersedia, `ui.js` memakai root untuk membaca perangkat
dengan salinan skrip kandidat di `/dev/rs4-ui-test.*`. Salinan ini dibuang setelah pembacaan.
`tests/ui/fixtures.js` menyediakan data awal; penulisan dari WebUI disimulasikan.

```sh
bash tests/run.sh
```

| Berkas | Yang diuji |
| --- | --- |
| `settings.sh` | Semua kontrol, kunci panel, resolusi khusus game, dan pemulihan setelah HP mati mendadak |
| `renderer.sh` | Dua daftar driver simulasi: pilihan per game, urutan paket, konflik penyunting, penolakan dari overlay, gagal tulis dan pemulihan saat dicopot |
| `games.sh` | Unity, Unreal, mesin tak dikenal, dan game Android biasa dikenali dan dibantu dengan cara yang sama |
| `turbo.sh` | Pengalihan CPU/GPU, pemulihan stabil, cas sambil main, RAM, voice changer, riwayat match, simulasi mode TranUSF tertinggal dan verifikasi profil MLBB |
| `xos.sh` | Rute Performa MLBB dan fallback, kesamaan tabel suhu, syarat boot dan pembacaan konfigurasi XOS. Tanpa mount |
| `smart.sh` | Jalur SIM dan IMS, tidur, RAM pekerja, pemeriksaan manual/mingguan, tren, sensor gagal dan retensi laporan |
| `bridge.sh` | Bypass, sakelar, kepemilikan XOS, pengaman, SmartPanel, pemulihan cas dan pekerja, syarat tugas siaga |
| `cpu.sh` | Pergantian governor dan pemulihannya, termasuk saat gagal di tengah |
| `boot.sh` | Pengaman boot: dua boot gagal mematikan modul, restart biasa tidak |
| `apps.sh`, `engine.sh`, `tracer.sh` | Penyiapan aplikasi, boot image, dan modul kernel |
| `card.sh` | Pekerja widget: kapan mengirim, kapan diam, permintaan yang ditolak, letak kartu, pemasangan aplikasi |
| `journal.sh` | Rotasi bersamaan, kunci tertahan, kegagalan tulis, pemisahan sumber, APK tidak menjawab, dan hapus log |
| `hud.sh` | Pembacaan sensor, ping, sisa waktu, peringatan, hitungan usapan dan pilihan info mini |
| `ui.js` | Seluruh WebUI, tiga putaran. Membaca jawaban asli HP lewat root, semua penulisan disimulasikan |

## Uji di HP sungguhan

**Renderer:** `bash tests/driver-device.sh` dari Termux di RS4 dengan `ecj` dan `dx`, tanpa root. Tiga proses
terpisah memberikan daftar paket dan pilihan simulasi ke `GraphicsEnvironment` XOS. Masing-masing membuat
permukaan EGL 4 × 4 di luar layar, menggambar, membaca piksel dan memeriksa `GL_RENDERER` serta galat GLES.
Pada build 000470054, Bawaan dan GLES Mali memberikan OpenGL ES 3.2; ANGLE memberikan OpenGL ES 3.1
lewat Vulkan 1.1.177. Uji ini tidak menulis setelan Android, memasang APK atau mengukur FPS game.

**Uji integrasi renderer** (opsional, root). Jalankan dengan game tertutup, bypass tidak aktif dan kedua daftar
driver Android masih kosong. Siapkan cadangan setelan terlebih dulu. Gunakan APK hasil kompilasi sendiri:

```sh
mkdir -p ~/uji
bash tests/app.sh renderer ~/uji
su -M -c "sh '$PWD/tests/driver-game.sh' '$HOME/uji'"
```

`driver-game.sh` memasang sementara `local.rs4.driverprobe`, APK `testOnly` berkategori game tanpa aktivitas
layar. Salinan pengontrol memakai direktori setelan RS4 tersendiri. Uji menulis entri Android **hanya untuk
paket uji**, membuka proses baru lewat penerima siaran, memeriksa renderer dan piksel, lalu memulihkan
pilihan dan menghapus APK. Pada RS4 build 000470054, empat PID berbeda menjalankan urutan **Bawaan → ANGLE →
GLES Mali → Bawaan**. Ketiga pilihan menghasilkan piksel `ff00ffff` tanpa galat. Ini menguji pemilihan
driver oleh Android, bukan FPS atau stabilitas pertandingan.

Untuk pengujian lapangan, lihat [Renderer per game](PANDUAN.md#renderer-per-game).

Untuk [#11](https://github.com/Torrayz/rs4-xos-compat-pack/issues/11), ulangi pada dua boot dengan
**Performa XOS untuk MLBB** aktif, APK RS4 1.2.3 terpasang dan Performa sudah tersimpan. Catat mode
fungsi TranUSF sebelum masuk. Buka MLBB pertama kali selama sekitar satu menit layar penuh tanpa mengganti
mode. Saat mode tertinggal, cocokkan satu permintaan di log modul dengan satu pengiriman di log APK, lalu
periksa [mode **dan** profil](PANDUAN.md#otomatis-saat-main) pada sampel susulan. Jika sejak awal sudah
sesuai, tidak perlu pengiriman; itu bukan uji pemulihan 0 → 2. Bandingkan dengan Seimbang, Hemat,
XArena nonaktif, APK tidak terpasang serta pemetaan nonaktif. Periksa pelepasan saat keluar. Tidak perlu
memanaskan HP.

Perlu root, layar menyala, dan tidak ada game yang berjalan. `screen.sh`, `webui.sh` dan `home.sh` memakai layar virtual.

```sh
mkdir -p ~/uji
bash hud/build.sh test ~/uji
su -c "CLASSPATH=$HOME/uji/hud-test.dex app_process /system/bin local.rs4.hud.Checks $HOME/uji/fixture-panel panel"
su -c "sh tests/screen.sh $HOME/uji"
su -c "sh tests/webui.sh $HOME/uji"

pkg install aapt openssl-tool
bash tests/app.sh host ~/uji
su -c "sh tests/home.sh $PWD/module $HOME/uji"

bash tests/app.sh game ~/uji
su -c "sh tests/newgame.sh /data/adb/modules/rs4_compat_pack $HOME/uji"
su -c "sh tests/live.sh $HOME/uji"
```

- `Checks … panel`: gambar ke bitmap dan periksa bidang ketuk kiri/kanan tanpa membuka layar. XOS memerlukan
  akses font sistem yang sama dengan overlay. Gunakan folder uji tersendiri.
- `screen.sh`: overlay sungguhan dengan sentuhan sungguhan, termasuk geser, lempar, lima halaman panel, ganti ukuran, dan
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

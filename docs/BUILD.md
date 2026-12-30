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
dibuat sekali di `~/.config/rs4-xos-compat-pack` dan tidak pernah masuk repo. Dengan kunci buatanmu sendiri modul tetap jalan:
aplikasi lama dicopot dulu, jadi widgetnya perlu ditambahkan lagi. `widget/stubs` hanya untuk kompilasi.

## Profil panas

`module/rs4_game.conf` dan `rs4_lite.conf` dibuat ulang dari profil game vendor yang ada di HP, bukan disalin ke repo ini:

```sh
pkg install bun
bun tools/thermal-profile.js
```

## Modul kernel

Lihat [kernel/pageowner](../kernel/pageowner).

## Uji tanpa root dan tanpa mengubah HP

```sh
bash tests/run.sh
```

| Berkas | Yang diuji |
| --- | --- |
| `settings.sh` | Semua kontrol, kunci panel, resolusi khusus game, dan pemulihan setelah HP mati mendadak |
| `games.sh` | Unity, Unreal, mesin tak dikenal, dan game Android biasa dikenali dan dibantu dengan cara yang sama |
| `turbo.sh` | Batas panas, cadangan RAM, batas bawah GPU, voice changer, riwayat match |
| `bridge.sh` | Bypass charging: menyambung, melepas, mencoba lagi, dan tidak merebut jeda milik XOS |
| `cpu.sh` | Pergantian governor dan pemulihannya, termasuk saat gagal di tengah |
| `boot.sh` | Pengaman boot: dua boot gagal mematikan modul, restart biasa tidak |
| `apps.sh`, `engine.sh`, `tracer.sh` | Penyiapan aplikasi, boot image, dan modul kernel |
| `card.sh` | Pekerja widget: kapan mengirim, kapan diam, permintaan yang ditolak, letak kartu, pemasangan aplikasi |
| `journal.sh` | Rotasi bersamaan, pemisahan sumber log, APK yang tidak menjawab, dan hapus log tanpa menghapus setelan |
| `hud.sh` | Pembacaan sensor, ping, sisa waktu, peringatan, dan hitungan usapan |
| `ui.js` | Seluruh WebUI, tiga putaran. Membaca jawaban asli HP lewat root, semua penulisan disimulasikan |

## Uji di HP sungguhan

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
su -c "sh tools/live-update.sh $PWD/out/RS4-XOS-Compatibility-Pack-v3.4.zip"
```

Versi lama disimpan, dan dikembalikan sendiri kalau mesin baru tidak mau berjalan. Bagian yang hanya dibaca saat boot
berlaku setelah restart berikutnya.

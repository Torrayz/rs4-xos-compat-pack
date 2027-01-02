# Penyelamatan

Baca ini **sebelum** memasang, supaya kamu sudah tahu jalannya kalau HP bermasalah.

Modul ini tidak menulis ke partisi `boot`, `system`, atau `vendor`. Semua perubahannya ada di `/data/adb` dan berlaku saat
HP menyala. Begitu modul tidak aktif, HP menyala tanpa perubahan apa pun dari modul ini. Aplikasi widget, kalau kamu
memasangnya, tinggal di `/data` seperti aplikasi biasa dan tidak ikut berjalan saat boot.

## 1. Otomatis: pengaman boot

`bootguard.sh` adalah hal pertama yang dijalankan modul saat HP menyala.

1. Catatan boot dinaikkan satu dan langsung disimpan.
2. Kalau Android selesai menyala dan `system_server` tetap hidup selama 60 detik, catatan itu dihapus.
3. Kalau dua boot berturut-turut tidak sampai ke situ, boot ketiga mematikan modul **sebelum** hal lain dijalankan.

Setelah itu, deskripsi modul di manager berubah menjadi "Dimatikan otomatis karena HP 2 kali gagal menyala". Kalau
penyebabnya sudah jelas dan bukan modul ini, nyalakan lagi dari manager lalu restart. Catatannya mulai dari nol.

Restart yang kamu minta sendiri tidak dihitung sebagai kegagalan. Mematikan HP dengan menahan tombol daya sebelum layar
kunci muncul **dihitung**, jadi kalau ragu, tunggu dua menit dulu.

> Pengaman ini baru bekerja setelah penyimpanan `/data` terbuka. Kalau HP berhenti sebelum itu, penyebabnya bukan modul
> ini, karena modul belum dijalankan.

## 2. Safe Mode KernelSU

1. Restart, atau matikan lalu nyalakan HP.
2. Begitu logo pertama muncul, tekan **volume bawah** berkali-kali, lebih dari 3 kali.
3. Android menyala dengan semua modul dilewati.
4. Buka ReSukiSU → **Modul**, matikan RS4 XOS Compatibility Pack, lalu restart biasa.

Aturan `initrc` tetap dibaca di Safe Mode. Milik modul ini hanya menunda satu layanan pengisian daya dan tidak menghalangi
HP menyala.

## 3. ADB

Kalau HP sampai ke animasi boot dan USB debugging sudah pernah diizinkan:

```sh
adb wait-for-device
adb shell su -c 'touch /data/adb/modules/rs4_compat_pack/disable'
adb reboot
```

## 4. Recovery

Perlu recovery yang bisa membuka enkripsi `/data`, misalnya TWRP untuk HP ini.

1. Masuk ke recovery dan buka `/data` dengan PIN atau polamu.
2. Buka **Advanced → File Manager**, lalu masuk ke `/data/adb/modules/rs4_compat_pack`.
3. Buat berkas kosong bernama `disable`. Lewat Terminal:
   ```sh
   touch /data/adb/modules/rs4_compat_pack/disable
   ```
4. Restart ke sistem.

Untuk menghapusnya sama sekali, buat berkas bernama `remove` di folder yang sama. Manager membersihkannya saat boot
berikutnya.

## 5. Fastboot

Jalan terakhir: flash `boot.img` bawaan ROM-mu tanpa KernelSU. Tanpa KernelSU, tidak ada modul yang berjalan. Data tidak
terhapus. Simpan `boot.img` itu di komputer **sebelum** memasang modul apa pun.

## Masalah kecil

| Gejala | Yang dilakukan |
| --- | --- |
| Panel notifikasi tetap terkunci di luar game | Seharusnya lepas sendiri paling lambat 20 detik. Paksa: `su -c 'cmd statusbar send-disable-flag none'`, atau restart |
| Resolusi game ingin dikembalikan | WebUI → Gaming → Resolusi game → **Asli**, atau `su -c 'cmd game reset NAMA.PAKET'` |
| Game gagal dibuka atau gambar rusak setelah ganti driver | Keluar dari game → aplikasi RS4 → Gaming → Renderer per game → **Bawaan** untuk game itu. Tutup proses game sepenuhnya lalu buka lagi |
| Hemat data atau Jangan ganggu tertinggal menyala | Modul mengembalikannya saat menyala lagi. Manual: Setelan Android |
| Overlay menutupi tombol game | Geser, atau dorong ke tepi layar. Posisi awal: WebUI → Gaming → Sesuaikan |
| HP terasa panas di game | Pakai mode Seimbang, atau matikan **Longgarkan batas panas** |
| WebUI kosong | Tutup manager dari layar aplikasi terbaru, lalu buka lagi |

## Melapor

Sertakan ini di [Issues](https://github.com/Torrayz/rs4-xos-compat-pack/issues), dan periksa dulu isinya sebelum dikirim:

```sh
su -c 'sh /data/adb/modules/rs4_compat_pack/action.sh status'
su -c 'logcat -d -s RS4BootGuard RS4MLFocus RS4XArenaBypass RS4Hud RS4TranCharge | tail -40'
```

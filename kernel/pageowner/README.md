# rs4_pageowner

Modul kernel 8,9 KB untuk itel RS4 dengan kernel **Aetherium 4.5 (12 September 2026)**. Mematikan pelacak `page_owner` yang
dinyalakan device tree pabrik, tanpa menulis partisi apa pun. Lisensi: **GPL-2.0**.

## Kenapa

Device tree mengirim `page_owner=on`, sedangkan kernel GKI boot dengan `stack_depot_disable=on`. Akibatnya kernel menelusuri
call stack di setiap permintaan dan pelepasan halaman RAM, lalu membuang hasilnya. Diukur di HP ini: biaya per halaman turun
31% di inti besar dan 34% di inti kecil setelah pelacaknya mati.

## Isi

| Berkas | Isi |
| --- | --- |
| `rs4_pageowner.c` | Sumber modul, tanpa header kernel |
| `build.sh` | Pembangun dengan clang 21. Hasilnya selalu sama persis dengan `module/rs4_pageowner.ko` |
| `memtest.c` | Uji integritas data (`stress DETIK MB PROSES`) dan biaya per halaman (`bench PUTARAN MB`) |
| `qemu/` | Menjalankan kernel asli dari `boot.img` di QEMU untuk menguji modul sebelum dipasang di HP |

```sh
pkg install clang
bash build.sh rs4_pageowner.ko
sha256sum rs4_pageowner.ko ../../module/rs4_pageowner.ko
```

`qemu/init-uji` memuat driver asli dari HP (`zsmalloc`, `zram`, `transsion_tranlog`, `tran_rhi`, `memfusion`). Driver itu milik
vendor dan tidak disertakan. Ambil sendiri dari `/vendor/lib/modules` HP-mu.

## Pengaman

- `pageowner.sh` hanya memuatnya bila `/proc/version` sama persis dan kedua parameter boot di atas ada. Kernel lain dibiarkan.
- Sebelum memuat, penanda ditulis dan baru dihapus setelah 60 detik. HP mati mendadak di antaranya? Fitur ini tetap mati
  pada boot berikutnya sampai dinyalakan lagi dari WebUI.

> [!WARNING]
> Jangan memuatnya di kernel lain. Tata letak `struct module` dan CRC simbolnya khusus kernel di atas, dan modul tanpa
> `__cfi_check` yang tepat membuat kernel ini panic.

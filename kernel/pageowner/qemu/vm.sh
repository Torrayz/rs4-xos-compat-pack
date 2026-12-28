#!/bin/bash
# vm.sh initrd cpu smp mem "tambahan cmdline" batas_detik
S=${S:?folder kerja berisi qemu/ dan bk/Image}
Q=$S/qemu/data/data/com.termux/files/usr; export LD_LIBRARY_PATH=$Q/lib:$Q/lib/pulseaudio:/data/data/com.termux/files/usr/lib
timeout -k 3 ${6:-100} $Q/bin/qemu-system-aarch64 -M virt,gic-version=3 -cpu ${2:-cortex-a76} -smp ${3:-4} -m ${4:-1024} -accel tcg,thread=multi -kernel $S/bk/Image -initrd "$1" -append "console=ttyAMA0 earlycon=pl011,0x9000000 loglevel=4 panic=-1 $5" -display none -monitor none -serial stdio -nic none -no-reboot </dev/null
echo "[qemu keluar $?]"

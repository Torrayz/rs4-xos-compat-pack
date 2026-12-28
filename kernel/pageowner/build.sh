#!/bin/bash
# Bangun rs4_pageowner.ko (clang 21 dari repo Termux). CLANG=/jalur/clang bila tidak terpasang.
set -eu; cd "$(dirname "$0")"
"${CLANG:-clang}" --target=aarch64-linux-gnu -march=armv8-a -std=gnu11 -O2 -Wall -Wextra -Werror -ffreestanding -fno-builtin -fno-common -fno-pic -fno-pie -mcmodel=small -mgeneral-regs-only -ffixed-x18 -fsanitize=shadow-call-stack -mbranch-protection=pac-ret+leaf+bti -fno-stack-protector -fno-asynchronous-unwind-tables -fno-unwind-tables -fno-ident -c rs4_pageowner.c -o "${1:-rs4_pageowner.ko}"

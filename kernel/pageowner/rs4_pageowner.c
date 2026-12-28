// SPDX-License-Identifier: GPL-2.0
/*
 * rs4_pageowner - matikan page_owner tanpa flash (itel RS4, GKI android12-5.10)
 *
 * Device tree pabrik mengirim page_owner=on, sedangkan GKI boot dengan
 * stack_depot_disable=on. Akibatnya kernel menelusuri call stack di setiap
 * alokasi dan pelepasan halaman RAM, lalu hasilnya selalu dibuang.
 *
 * Muat  : static_key_disable(&page_owner_inited), 13 titik patch jadi NOP.
 * Lepas : static_key_enable(&page_owner_inited), kembali seperti semula.
 * Tabel page_ext sengaja tidak disentuh karena zram.ko dan memfusion.ko
 * menyimpan penanda halaman di dalamnya.
 *
 * Tidak memakai header kernel; tata letak struct module dicocokkan dengan
 * modul pabrik (CRC module_layout 0x7c24b32d).
 */
typedef unsigned int u32;
typedef unsigned long u64;

struct static_key { int enabled; int pad; void *entries; };

extern struct static_key page_owner_inited;
extern int static_key_count(struct static_key *key);
extern void static_key_disable(struct static_key *key);
extern void static_key_enable(struct static_key *key);
extern int printk(const char *fmt, ...);

#define __sec(x) __attribute__((section(x), used))

/* CFI: kernel panic bila modul tidak punya __cfi_check. Harus rata halaman. */
__attribute__((aligned(4096), used, noinline))
void __cfi_check(u64 id, void *ptr, void *diag)
{
	(void)id; (void)ptr; (void)diag;
}

__sec(".init.text") int init_module(void)
{
	if (static_key_count(&page_owner_inited) != 1)
		return -19;	/* -ENODEV: sudah mati atau keadaan tak dikenal */
	static_key_disable(&page_owner_inited);
	printk("\0016rs4_pageowner: page_owner mati\n");
	return 0;
}

__sec(".exit.text") void cleanup_module(void)
{
	static_key_enable(&page_owner_inited);
	printk("\0016rs4_pageowner: page_owner menyala lagi\n");
}

struct module_blob {
	char pad0[0x18];
	char name[56];
	char pad1[0x190 - 0x18 - 56];
	int (*init)(void);
	char pad2[0x3c0 - 0x198];
	void (*exit)(void);
	char pad3[0x400 - 0x3c8];
};
_Static_assert(sizeof(struct module_blob) == 1024, "ukuran struct module");
_Static_assert(__builtin_offsetof(struct module_blob, init) == 0x190, "init");
_Static_assert(__builtin_offsetof(struct module_blob, exit) == 0x3c0, "exit");

__attribute__((section(".gnu.linkonce.this_module"), aligned(64), used))
struct module_blob __this_module = {
	.name = "rs4_pageowner",
	.init = init_module,
	.exit = cleanup_module,
};

struct modversion_info { u64 crc; char name[56]; };
__attribute__((section("__versions"), aligned(8), used))
static const struct modversion_info ____versions[] = {
	{ 0x7c24b32d, "module_layout" },
	{ 0xda1512e5, "page_owner_inited" },
	{ 0x389b64a2, "static_key_count" },
	{ 0xb912560d, "static_key_disable" },
	{ 0x6b2b69f7, "static_key_enable" },
	{ 0xc5850110, "printk" },
};

#define MODINFO(id, s) __attribute__((section(".modinfo"), aligned(1), used)) static const char __mi_##id[] = s
MODINFO(lic, "license=GPL");
MODINFO(desc, "description=Matikan page_owner di itel RS4 tanpa flash");
MODINFO(dep, "depends=");
MODINFO(name, "name=rs4_pageowner");
MODINFO(magic, "vermagic=5.10.269-Aetherium4.5-Singularity++ SMP preempt mod_unload modversions aarch64");

/* Seksi yang diwajibkan pemuat modul arm64 (PLT dan trampolin ftrace). */
__asm__(".section .plt,\"ax\",@progbits\n\t.byte 0\n"
	".section .init.plt,\"ax\",@progbits\n\t.byte 0\n"
	".section .text.ftrace_trampoline,\"ax\",@progbits\n\t.byte 0\n"
	".text\n");

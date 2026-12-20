// SPDX-License-Identifier: GPL-2.0+
/*
 * DaveOS handoff: bootelf normally jumps with U-Boot's MMU/caches still on.
 * DaveOS entry (like QEMU -kernel) expects EL1 with MMU off and the FDT
 * physical address in x0. Call cleanup_before_linux(), then enter with the
 * ARM64 Linux register convention (x0=fdt).
 */
#include <stdio.h>
#include <elf.h>
#include <asm/global_data.h>
#include <asm/u-boot-arm.h>

DECLARE_GLOBAL_DATA_PTR;

unsigned long bootelf_exec(ulong (*entry)(int, char *const[]), int argc,
			   char *const argv[])
{
	typedef unsigned long (*daveos_entry_t)(unsigned long fdt,
						unsigned long res0,
						unsigned long res1,
						unsigned long res2);
	daveos_entry_t kern = (daveos_entry_t)(uintptr_t)entry;
	unsigned long fdt = (unsigned long)gd->fdt_blob;

	(void)argc;
	(void)argv;
	printf("DaveOS: ELF loaded, jumping to 0x%lx fdt=0x%lx\n",
	       (unsigned long)(uintptr_t)entry, fdt);
	cleanup_before_linux();
	return kern(fdt, 0, 0, 0);
}

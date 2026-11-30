// SPDX-License-Identifier: GPL-2.0+
/*
 * DaveOS handoff: bootelf normally jumps with U-Boot's MMU/caches still on.
 * DaveOS entry (like QEMU -kernel) expects EL1 with MMU off. Call the same
 * cleanup used by booti/bootm, then enter the image.
 */
#include <elf.h>
#include <asm/u-boot-arm.h>

unsigned long bootelf_exec(ulong (*entry)(int, char *const[]), int argc,
			   char *const argv[])
{
	cleanup_before_linux();
	return entry(argc, argv);
}

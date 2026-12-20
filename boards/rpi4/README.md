# Raspberry Pi 4 Model B

- Defconfig: `rpi_4_defconfig`
- Artifact: `../../out/rpi4/u-boot.bin`

DaveOS autoboot `fatload`s `kernel.elf` to `0x10000000` (above the
~86 MiB PT_LOAD into `0x80000`, and inside Pi 4 available DRAM / LMB)
and runs `bootelf -p`. The handoff passes `gd->fdt_blob` in `x0` after
`cleanup_before_linux()`.

If the FAT file `uboot-only` is present (`test -e mmc 0:1 uboot-only`),
U-Boot prints a serial-check message and stops at the prompt instead
(see DaveOS `//:rpi4_uboot_sd_img`).

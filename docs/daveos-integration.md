# Integrating with DaveOS

## Direct `-kernel` (no U-Boot)

DaveOS QEMU launchers can still use:

```text
qemu-system-aarch64 -machine virt … -kernel kernel.elf
```

QEMU loads the ELF and jumps to it. There is no firmware stage.

## Multi-stage: `-bios` U-Boot → `bootelf` → DaveOS

Packaging fragment `boards/qemu-aarch64/daveos.config` sets:

```text
bootcmd=setenv autostart yes; bootelf -p 0x43000000
bootdelay=-2
CONFIG_ARMV8_SWITCH_TO_EL1=y
```

and `daveos_bootelf_exec.c` calls `cleanup_before_linux()` before the jump
(DaveOS expects EL1 with MMU off, like QEMU `-kernel`).

DaveOS launchers (`//:qemu_uboot_cmd`, `//:qemu_uboot_smoke`) do:

```bash
qemu-system-aarch64 -M virt -cpu cortex-a72 -m 512 -serial stdio \
  -device loader,file=bootargs.dtb,addr=0x47e00000,force-raw=on \
  -device loader,file=kernel.elf,addr=0x43000000,force-raw=on \
  -bios u-boot-qemu-aarch64.bin \
  … virtio-blk …
```

Notes:

- `force-raw=on` is required for `kernel.elf` so QEMU stages the file bytes
  at `0x43000000` instead of parsing PT_LOAD itself.
- `bootelf -p` uses `p_paddr` (physical). Without `-p`, U-Boot loads
  higher-half section vaddrs and aborts.
- `autostart=yes` is required or `bootelf` only loads and returns.
- Bootargs DTB stays at `0x47e00000` (`BOARD_FDT_FALLBACK_PHYS`); `bootelf`
  leaves `x0 !=` a DTB, so DaveOS uses that fallback.
- Sync the binary into DaveOS with `firmware/sync_uboot.sh`.

## License boundary

U-Boot = GPL-2.0 (separate program). DaveOS = Apache-2.0. Do not compile
U-Boot sources into the DaveOS kernel; shipping `u-boot.bin` next to DaveOS
is fine.

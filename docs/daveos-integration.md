# Integrating with DaveOS

## Today (no U-Boot)

DaveOS QEMU launchers use:

```text
qemu-system-aarch64 -machine virt … -kernel kernel.elf
```

QEMU loads the ELF and jumps to it. There is no firmware stage.

## With this U-Boot build

1. Produce `out/qemu-aarch64/u-boot.bin` from this repo.
2. Start QEMU with U-Boot as firmware:

```bash
qemu-system-aarch64 -machine virt -cpu cortex-a57 -nographic \
  -bios /path/to/daveos-uboot/out/qemu-aarch64/u-boot.bin \
  -drive if=none,file=rootfs.img,format=raw,id=hd0 \
  -device virtio-blk-device,drive=hd0
```

3. From the U-Boot prompt, load DaveOS (once the image layout and load
   addresses are finalized), for example:

```text
=> virtio scan
=> ext4load virtio 0:1 ${kernel_addr_r} /boot/kernel.elf
=> bootelf ${kernel_addr_r}
```

Exact commands depend on DaveOS’s final boot image format (ELF vs Image),
load address, and whether an FDT is passed in `x0` (DaveOS currently works
around QEMU `-kernel` leaving `x0 == 0` via a loader FDT).

## Suggested DaveOS wiring

- Bazel/`Makefile` target that depends on a released or locally built
  `u-boot.bin` path (env `DAVEOS_UBOOT_BIN` or a submodule/release download).
- Optional `qemu_uboot` launcher next to `qemu_cmd` / `qemu_smoke` that uses
  `-bios` and a disk that contains `/boot/kernel.elf`.
- Keep U-Boot out of the DaveOS Apache-2.0 tree; consume only the binary.

## License boundary

U-Boot = GPL-2.0 (separate program). DaveOS = Apache-2.0. Do not compile
U-Boot sources into the DaveOS kernel.

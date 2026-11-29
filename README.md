# daveos-uboot

Pinned [U-Boot](https://github.com/u-boot/u-boot) builds for [DaveOS](https://github.com/dallison/daveos).

U-Boot itself is **GPL-2.0**. This repo’s packaging scripts and docs are
**Apache-2.0**. Ship U-Boot as a separate binary; do not link it into DaveOS.

## Current target

| Board | Defconfig | Artifact |
|-------|-----------|----------|
| QEMU `virt` aarch64 | `qemu_arm64_defconfig` | `out/qemu-aarch64/u-boot.bin` |

Built with **Clang** for the aarch64 target (U-Boot derives `--target` /
`-ffixed-x18` from `CROSS_COMPILE`) and GNU `aarch64-elf-*` /
`aarch64-linux-gnu-*` binutils for assemble/link.

## Build (QEMU aarch64)

```bash
git submodule update --init --depth 1
./scripts/build-qemu-aarch64.sh
```

Requirements (macOS Homebrew):

```bash
brew install llvm make aarch64-elf-binutils bison flex openssl@3 python3 swig
```

Use Homebrew `llvm` for the target compiler — Apple Clang has been observed
to hang in DRAM init under QEMU for this defconfig. Host tools use
`/usr/bin/clang` when present.

On Linux: `clang`, `bison`, `flex`, `python3`, `swig`, and
`binutils-aarch64-linux-gnu` (set `CROSS_COMPILE=aarch64-linux-gnu-`).

## Run under QEMU

```bash
./scripts/run-qemu-aarch64.sh
# or:
qemu-system-aarch64 -machine virt -cpu cortex-a57 -nographic \
  -bios out/qemu-aarch64/u-boot.bin
```

Quit with `Ctrl-A X`.

## DaveOS integration

DaveOS today boots with QEMU `-kernel kernel.elf`. To go through U-Boot:

1. Build this repo’s `out/qemu-aarch64/u-boot.bin`.
2. Launch QEMU with `-bios` pointing at that binary.
3. From the U-Boot prompt (or a `boot.cmd` / environment), load the DaveOS
   kernel from virtio disk / TFTP and `booti` / `bootelf` as appropriate.

See [`docs/daveos-integration.md`](docs/daveos-integration.md).

Suggested DaveOS wiring: `DAVEOS_UBOOT_BIN` env / Bazel data dep on the
released artifact; a `qemu_uboot` launcher next to `qemu_cmd`.

## Layout

```
third_party/u-boot/   # submodule, pinned tag (see .gitmodules / VERSION)
scripts/              # build + run helpers
boards/qemu-aarch64/  # board notes / config fragment
out/                  # build products (gitignored)
```

## License

- Packaging / scripts / docs: Apache-2.0 (see `LICENSE`)
- `third_party/u-boot`: GPL-2.0 (upstream)

#!/usr/bin/env bash
# Build U-Boot for Raspberry Pi 4 aarch64 with Clang + GNU aarch64 binutils.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=/dev/null
source "$ROOT/VERSION"
BOARD=rpi4
DEFCONFIG=rpi_4_defconfig

SRC="$ROOT/third_party/u-boot"
BUILD="$ROOT/out/rpi4/build"
DEST="$ROOT/out/rpi4"

if [[ ! -f "$SRC/Makefile" ]]; then
  echo "error: U-Boot submodule missing; run: git submodule update --init" >&2
  exit 1
fi

# U-Boot requires GNU make (macOS /usr/bin/make is BSD make).
if [[ -z "${MAKE:-}" ]]; then
  if command -v gmake >/dev/null 2>&1; then
    MAKE=gmake
  else
    MAKE=make
  fi
fi
if ! "$MAKE" --version 2>/dev/null | head -1 | grep -qi 'GNU'; then
  echo "error: need GNU make (brew install make → gmake)" >&2
  exit 1
fi

# Target compiler: prefer Homebrew LLVM clang. Apple clang can produce a
# qemu_arm64 image that hangs in DRAM init under QEMU.
pick_clang() {
  if [[ -n "${CLANG:-}" ]]; then
    echo "$CLANG"
    return
  fi
  if [[ -x /opt/homebrew/opt/llvm/bin/clang ]]; then
    echo /opt/homebrew/opt/llvm/bin/clang
    return
  fi
  if [[ -x /usr/local/opt/llvm/bin/clang ]]; then
    echo /usr/local/opt/llvm/bin/clang
    return
  fi
  command -v clang
}
CLANG="$(pick_clang)"
if [[ -z "$CLANG" || ! -x "$CLANG" ]]; then
  echo "error: clang not found (brew install llvm, or set CLANG=...)" >&2
  exit 1
fi

# Host tools: prefer system/Apple clang; Homebrew LLVM 23+ can break host LD.
if [[ -z "${HOSTCC:-}" ]]; then
  if [[ -x /usr/bin/clang ]]; then
    HOSTCC=/usr/bin/clang
  else
    HOSTCC="$CLANG"
  fi
fi

# Prefer aarch64-elf- (Homebrew) then aarch64-linux-gnu- (Debian/Ubuntu).
if [[ -z "${CROSS_COMPILE:-}" ]]; then
  if command -v aarch64-elf-as >/dev/null 2>&1; then
    CROSS_COMPILE=aarch64-elf-
  elif command -v aarch64-linux-gnu-as >/dev/null 2>&1; then
    CROSS_COMPILE=aarch64-linux-gnu-
  else
    echo "error: need aarch64-elf-as or aarch64-linux-gnu-as (CROSS_COMPILE)" >&2
    exit 1
  fi
fi

JOBS="${JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4)}"

mkdir -p "$BUILD" "$DEST"

FRAGMENT="$ROOT/boards/rpi4/daveos.config"
BOOTELF_OVERRIDE="$ROOT/boards/rpi4/daveos_bootelf_exec.c"
BOARD_DIR="$SRC/board/raspberrypi/rpi"

# Inject DaveOS bootelf_exec override (cleanup_before_linux before jump).
# Upstream bootelf_exec is a strong symbol; mark it weak so the board
# override can replace it (idempotent across rebuilds).
ELF_C="$SRC/lib/elf.c"
if [[ -f "$BOOTELF_OVERRIDE" && -f "$ELF_C" ]]; then
  if ! grep -q '^__weak unsigned long bootelf_exec' "$ELF_C"; then
    echo "==> mark bootelf_exec __weak in lib/elf.c"
    sed -i.bak 's/^unsigned long bootelf_exec/__weak unsigned long bootelf_exec/' "$ELF_C"
    rm -f "$ELF_C.bak"
  fi
  echo "==> install daveos_bootelf_exec.c into $BOARD_DIR"
  cp -f "$BOOTELF_OVERRIDE" "$BOARD_DIR/daveos_bootelf_exec.c"
  if ! grep -q 'daveos_bootelf_exec.o' "$BOARD_DIR/Makefile"; then
    echo 'obj-y	+= daveos_bootelf_exec.o' >>"$BOARD_DIR/Makefile"
  fi
fi

echo "==> defconfig $DEFCONFIG (tag $UBOOT_TAG)"
"$MAKE" -C "$SRC" O="$BUILD" HOSTCC="$HOSTCC" "$DEFCONFIG"
if [[ -f "$FRAGMENT" ]]; then
  echo "==> apply $FRAGMENT"
  # BSD/macOS-safe: append Kconfig fragment lines and olddefconfig.
  # (upstream merge_config.sh uses GNU cp/sed options).
  # Keep Kconfig disable lines (`# CONFIG_FOO is not set`); drop other comments.
  grep -E '^(CONFIG_|# CONFIG_.* is not set$)' "$FRAGMENT" >>"$BUILD/.config" || true
  # Force-disable EFI capsule host tool even if defconfig enabled it.
  if grep -q '^CONFIG_TOOLS_MKEFICAPSULE=y' "$BUILD/.config"; then
    sed -i.bak 's/^CONFIG_TOOLS_MKEFICAPSULE=y/# CONFIG_TOOLS_MKEFICAPSULE is not set/' \
      "$BUILD/.config"
    rm -f "$BUILD/.config.bak"
  fi
  "$MAKE" -C "$SRC" O="$BUILD" HOSTCC="$HOSTCC" olddefconfig
fi

# Homebrew OpenSSL headers for host tools when present.
if [[ -d /opt/homebrew/opt/openssl@3 ]]; then
  export HOSTCFLAGS="${HOSTCFLAGS:-} -I/opt/homebrew/opt/openssl@3/include"
  export HOSTLDFLAGS="${HOSTLDFLAGS:-} -L/opt/homebrew/opt/openssl@3/lib"
  export PKG_CONFIG_PATH="/opt/homebrew/opt/openssl@3/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
fi

# Let U-Boot's Makefile derive --target from CROSS_COMPILE and keep
# arch flags such as -ffixed-x18 (required for Clang AArch64).
echo "==> build HOSTCC=$HOSTCC CC=$CLANG CROSS_COMPILE=$CROSS_COMPILE"
# The first make after defconfig can compile with stale arch flags; retry once.
if ! "$MAKE" -C "$SRC" O="$BUILD" -j"$JOBS" \
  HOSTCC="$HOSTCC" \
  CROSS_COMPILE="$CROSS_COMPILE" \
  CC="$CLANG"; then
  echo "==> retry U-Boot build"
  "$MAKE" -C "$SRC" O="$BUILD" -j"$JOBS" \
    HOSTCC="$HOSTCC" \
    CROSS_COMPILE="$CROSS_COMPILE" \
    CC="$CLANG"
fi

cp -f "$BUILD/u-boot.bin" "$DEST/u-boot.bin"
cp -f "$BUILD/u-boot" "$DEST/u-boot.elf" 2>/dev/null || true
if [[ -f "$BUILD/u-boot.dtb" ]]; then
  cp -f "$BUILD/u-boot.dtb" "$DEST/u-boot.dtb"
fi

{
  echo "uboot_tag=$UBOOT_TAG"
  echo "defconfig=$DEFCONFIG"
  echo "hostcc=$($HOSTCC --version | head -1)"
  echo "cc=$($CLANG --version | head -1)"
  echo "cross_compile=$CROSS_COMPILE"
  echo "built=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} >"$DEST/build-info.txt"

echo "==> artifacts in $DEST"
ls -la "$DEST"

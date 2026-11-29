#!/usr/bin/env bash
# Boot the QEMU aarch64 U-Boot image (serial console).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIOS="${1:-$ROOT/out/qemu-aarch64/u-boot.bin}"
QEMU="${QEMU:-qemu-system-aarch64}"

if [[ ! -f "$BIOS" ]]; then
  echo "error: missing $BIOS — run ./scripts/build-qemu-aarch64.sh first" >&2
  exit 1
fi

exec "$QEMU" \
  -machine virt \
  -cpu cortex-a57 \
  -m 512 \
  -nographic \
  -bios "$BIOS"

#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:-out/chainhunter-base.raw}"
[ -f "$IMAGE" ] || { echo "Missing image: $IMAGE" >&2; exit 2; }
command -v qemu-system-x86_64 >/dev/null 2>&1 || { echo "qemu-system-x86_64 required" >&2; exit 2; }

timeout 300 qemu-system-x86_64 \
  -m 2048 \
  -smp 2 \
  -nographic \
  -no-reboot \
  -drive "file=${IMAGE},format=raw,if=virtio" \
  -net none

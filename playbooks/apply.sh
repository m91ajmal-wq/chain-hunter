#!/usr/bin/env bash
set -euo pipefail

MANIFEST="config/manifest.json"
MODE="${1:---dry-run}"

command -v jq >/dev/null 2>&1 || exit 2
[ -r "$MANIFEST" ] || exit 2

case "$MODE" in
  --dry-run)
    [ -r config/nftables/base.nft ] || exit 1
    echo "DRY-RUN apply: release=$(jq -r '.release' "$MANIFEST") revert_seconds=$(jq -r '.revert_seconds' "$MANIFEST")"
    exit 0
    ;;
  --status)
    ls -la "${CHAINHUNTER_STATE_ROOT:-/var/lib/chainhunter/txn}" 2>/dev/null || echo "NO_STATE"
    exit 0
    ;;
  *)
    echo "Use --dry-run or --status in local Termux/proot mode" >&2
    exit 2
    ;;
esac

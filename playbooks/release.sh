#!/usr/bin/env bash
set -euo pipefail

ARTIFACT="${1:-out/chainhunter-base.raw.xz}"
OUT_DIR="${2:-release}"

[ -f "$ARTIFACT" ] || { echo "Missing artifact: $ARTIFACT" >&2; exit 2; }
mkdir -p "$OUT_DIR"

base="$(basename "$ARTIFACT")"
cp -p "$ARTIFACT" "${OUT_DIR}/${base}"
(cd "$OUT_DIR" && sha256sum "$base" > "${base}.sha256")

if [ -n "${CHAINHUNTER_SIGN_KEY:-}" ] && command -v gpg >/dev/null 2>&1; then
  gpg --batch --yes --armor --detach-sign --default-key "$CHAINHUNTER_SIGN_KEY" \
    --output "${OUT_DIR}/${base}.asc" "${OUT_DIR}/${base}"
fi

echo "PACKAGED: ${OUT_DIR}/${base}"
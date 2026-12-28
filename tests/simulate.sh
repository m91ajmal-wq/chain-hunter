#!/usr/bin/env bash
set -euo pipefail

MARKER="/etc/chainhunter-ci-lab"
if [ "${CHAINHUNTER_CI_LAB:-}" != "1" ] && [ ! -f "$MARKER" ]; then
  echo "REFUSED: missing CI lab marker" >&2
  exit 2
fi

if command -v ip >/dev/null 2>&1 && ip route show default 2>/dev/null | grep -q .; then
  echo "REFUSED: lab network has a default route" >&2
  exit 2
fi

./playbooks/apply.sh --dry-run
./playbooks/contain.sh --dry-run
./playbooks/contain.sh --status >/dev/null
echo "PASS: simulate baseline"

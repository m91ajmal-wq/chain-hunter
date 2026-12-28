#!/usr/bin/env bash
set -euo pipefail

before_sum="$(find config playbooks hooks -type f -exec sha256sum {} + | sort | sha256sum)"
./playbooks/apply.sh --dry-run
./playbooks/contain.sh --dry-run
after_sum="$(find config playbooks hooks -type f -exec sha256sum {} + | sort | sha256sum)"

[ "$before_sum" = "$after_sum" ] || { echo "FAIL: dry-run mutated repo state" >&2; exit 1; }
echo "PASS: dryrun"

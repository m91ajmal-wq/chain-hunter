#!/usr/bin/env bash
set -euo pipefail

OUT_FILE="${CHAINHUNTER_DETECT_OUT:-/var/log/chainhunter-detect.jsonl}"
INTERVAL="${CHAINHUNTER_DETECT_INTERVAL:-5}"

mkdir -p "$(dirname "$OUT_FILE")"

emit_event() {
  local severity="$1" rule="$2" detail="$3"
  local ts
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '{"ts":"%s","severity":"%s","rule":"%s","detail":"%s"}\n' \
    "$ts" "$severity" "$rule" "$detail" >> "$OUT_FILE"
}

if command -v journalctl >/dev/null 2>&1; then
  journalctl -u ssh -u sshd -u auditd --since "-${INTERVAL}s" --no-pager -o short-iso 2>/dev/null \
    | awk '
      /Failed password|Invalid user|authentication failure/ { print "HIGH|auth_failure|" $0 }
      /sudoers|POSSIBLE BREAK-IN ATTEMPT/ { print "MEDIUM|priv_probe|" $0 }
    ' | while IFS='|' read -r sev rule msg; do
        safe_msg="${msg//\"/\'}"
        emit_event "$sev" "$rule" "$safe_msg"
      done
fi

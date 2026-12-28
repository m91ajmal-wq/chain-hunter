#!/usr/bin/env bash
set -euo pipefail

MANIFEST="config/manifest.json"
MODE=""
ROOTDIR=""
FAILURES=0

usage() {
  echo "Usage: $0 --static <rootdir> | --live" >&2
  exit 2
}

record() {
  local id="$1" status="$2" detail="$3"
  printf '%-10s %-4s %s\n' "$id" "$status" "$detail"
  [ "$status" = "FAIL" ] && FAILURES=$((FAILURES + 1))
}

[ -r "$MANIFEST" ] || { echo "Missing $MANIFEST" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "jq required" >&2; exit 2; }

case "${1:-}" in
  --static)
    MODE="static"
    ROOTDIR="${2:-}"
    [ -n "$ROOTDIR" ] && [ -d "$ROOTDIR" ] || usage
    ;;
  --live)
    MODE="live"
    ;;
  *)
    usage
    ;;
esac

if [ "$MODE" = "static" ]; then
  SSH_CONF="$ROOTDIR/etc/ssh/sshd_config.d/10-loopback.conf"
  if [ -r "$SSH_CONF" ] && grep -qE '^\s*ListenAddress\s+127\.0\.0\.1' "$SSH_CONF" \
    && grep -qE '^\s*PermitRootLogin\s+no' "$SSH_CONF" \
    && grep -qE '^\s*PasswordAuthentication\s+no' "$SSH_CONF" \
    && { [ ! -e "$ROOTDIR/etc/systemd/system/ssh.socket" ] || [ -L "$ROOTDIR/etc/systemd/system/ssh.socket" ]; }; then
    record "SSH" "PASS" "loopback config & no active ssh.socket"
  else
    record "SSH" "FAIL" "ssh config or socket invariant"
  fi

  NFT_BIN="$(command -v nft || true)"
  if [ -r "$ROOTDIR/etc/nftables/base.nft" ] && [ -n "$NFT_BIN" ] && "$NFT_BIN" -c -f "$ROOTDIR/etc/nftables/base.nft" >/dev/null 2>&1; then
    record "Firewall" "PASS" "base.nft syntax valid"
  else
    record "Firewall" "FAIL" "nft unavailable or base.nft invalid"
  fi

  AUDIT_RULES="$ROOTDIR/etc/audit/rules.d/50-baseline.rules"
  AUDIT_OK=1
  if [ -r "$AUDIT_RULES" ]; then
    while IFS= read -r key; do
      grep -qE -- "-k[[:space:]]+$key([[:space:]]|$)" "$AUDIT_RULES" || AUDIT_OK=0
    done < <(jq -r '.audit_keys[]' "$MANIFEST")
  else
    AUDIT_OK=0
  fi
  if [ "$AUDIT_OK" -eq 1 ]; then
    record "Audit" "PASS" "all manifest audit_keys present"
else
    record "Audit" "FAIL" "missing audit_keys"
fi

  UID0_COUNT="$(awk -F: '$3 == 0 { c++ } END { print c+0 }' "$ROOTDIR/etc/passwd" 2>/dev/null || echo 0)"
  ROOT_HASH="$(awk -F: '$1 == "root" { print $2 }' "$ROOTDIR/etc/shadow" 2>/dev/null || true)"
  if [ "$UID0_COUNT" -eq 1 ] && [[ "$ROOT_HASH" == \!* || "$ROOT_HASH" == \** ]] && [ ! -s "$ROOTDIR/root/.ssh/authorized_keys" ]; then
    record "Root" "PASS" "single UID 0, locked shadow, no authorized_keys"
  else
    record "Root" "FAIL" "root account invariant failed"
  fi

  SVC_OK=1
  while IFS= read -r svc; do
    [ -e "$ROOTDIR/etc/systemd/system/multi-user.target.wants/${svc}.service" ] || SVC_OK=0
  done < <(jq -r '.required_services[]' "$MANIFEST")
  if [ "$SVC_OK" -eq 1 ]; then
    record "Services" "PASS" "required service symlinks present"
else
    record "Services" "FAIL" "missing service symlinks"
fi

  if find "$ROOTDIR/etc/ssh" -maxdepth 1 -name 'ssh_host_*' 2>/dev/null | grep -q .; then
    record "Secrets" "FAIL" "baked ssh host keys found"
  else
    record "Secrets" "PASS" "no baked host keys"
  fi
else
  if command -v sshd >/dev/null 2>&1 && sshd -T 2>/dev/null | grep -qE '^listenaddress 127\.0\.0\.1'; then
    record "SSH" "PASS" "sshd -T loopback"
  else
    record "SSH" "FAIL" "sshd -T loopback check failed"
  fi

  if command -v nft >/dev/null 2>&1 && nft list ruleset 2>/dev/null | grep -q 'policy drop'; then
    record "Firewall" "PASS" "drop policy active"
  else
    record "Firewall" "FAIL" "nft ruleset missing drop policy"
  fi

  if command -v auditctl >/dev/null 2>&1 && auditctl -s 2>/dev/null | grep -qE 'enabled[[:space:]]+[12]'; then
    record "Audit" "PASS" "auditd enabled"
  else
    record "Audit" "FAIL" "auditd not enabled"
  fi

  if passwd -S root 2>/dev/null | grep -qE '\s(L|LK)\b'; then
    record "Root" "PASS" "passwd -S root locked"
  else
    record "Root" "FAIL" "root not locked"
  fi

  SVC_OK=1
  while IFS= read -r svc; do
    systemctl is-active --quiet "$svc" || SVC_OK=0
  done < <(jq -r '.required_services[]' "$MANIFEST")
  if [ "$SVC_OK" -eq 1 ]; then
    record "Services" "PASS" "all required services active"
else
    record "Services" "FAIL" "service inactive"
fi

  if ls /etc/ssh/ssh_host_* >/dev/null 2>&1; then
    record "Secrets" "PASS" "host keys generated"
  else
    record "Secrets" "FAIL" "no host keys found"
  fi
fi

if [ "$FAILURES" -eq 0 ]; then
    exit 0
else
    exit 1
fi

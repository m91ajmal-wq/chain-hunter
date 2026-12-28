# ChainHunter Kali Linux Hardening Project

## Project Layout

```
chain-hunter/
├── .gitignore          # Local staging and build artifacts ignored
├── config/             # Hardening configuration files
│   ├── manifest.json   # Schema v1: audit_keys, required_services, revert/hold times
│   ├── mkosi.conf      # mkosi build pins mirroring manifest
│   ├── nftables/
│   │   ├── base.nft    # Firewall: drop-all policy, loopback/established allow
│   │   └── isolate.nft # Containment: 1.5km radius, port 22 only
│   ├── ssh/10-loopback.conf  # SSH: loopback-only, key-only auth, no root/password
│   ├── sysctl/60-hardening.conf  # Sysctl: IP forwarding off, stealth settings
│   ├── audit/50-baseline.rules   # Audit: file integrity & time-change monitoring
│   ├── rsyslog/60-siem.conf      # SIEM log forwarding
│   └── detect/detect.service  # Detection collector systemd service
├── hooks/              # Operational scripts
│   ├── mkosi.postinst      # mkosi post-install hook
│   └── verify-image.sh     # Static verification (--static <rootdir> | --live)
├── playbooks/          # Automated operation playbooks
│   ├── apply.sh        # Apply configuration to live system
│   ├── contain.sh      # Network containment
│   └── release.sh      # Package, checksum, and sign release artifacts
├── tests/              # Validation test suite
│   ├── dryrun.sh       # Dry-run state integrity test
│   ├── boot.sh         # QEMU boot test
│   └── simulate.sh     # CI lab simulation
├── .github/workflows/
│   ├── ci.yml          # Lint, dry-run, build, boot, simulate jobs
│   └── release.yml     # Release pipeline (tagged releases)
└── etc/                # Local mock /etc/ for verify-image.sh static checks
    ├── passwd          # root:x:0:0:root:/root:/bin/bash
    ├── shadow          # root:!* (locked)
    ├── ssh/sshd_config.d/10-loopback.conf
    ├── nftables/base.nft
    ├── audit/rules.d/50-baseline.rules
    └── systemd/system/multi-user.target.wants/ssh.service
```

## Termux Dry-Run Commands

```bash
# Static verification against chain-hunter config
bash hooks/verify-image.sh --static .

# Live checks against host system
bash hooks/verify-image.sh --live

# Lint all shell scripts
for f in hooks/*.sh playbooks/*.sh tests/*.sh; do bash -n "$f"; done

# Validate manifest JSON
jq -e . config/manifest.json >/dev/null && echo "JSON valid"
```

## Verification Flow

### Static Mode (`--static <rootdir>`)
Checks a root filesystem directory for compliance:

| Check | Description |
|-------|-------------|
| **SSH** | Loopback config (127.0.0.1), PermitRootLogin no, PasswordAuthentication no, no ssh.socket |
| **Firewall** | nftables base.nft syntax valid (nft must be available) |
| **Audit** | All manifest audit_keys present in 50-baseline.rules |
| **Root** | Single UID 0, locked shadow (`!*` or `**`), no authorized_keys |
| **Services** | Required service symlinks present in multi-user.target.wants/ |
| **Secrets** | No baked SSH host keys in /etc/ssh |

### Live Mode (`--live`)
Checks the running host system:

| Check | Description |
|-------|-------------|
| **SSH** | `sshd -T loopback` listenaddress 127.0.0.1 |
| **Firewall** | nft ruleset has `policy drop` |
| **Audit** | `auditctl -s` shows auditd enabled |
| **Root** | `passwd -S root` shows locked account |
| **Services** | `systemctl is-active` for required services |
| **Secrets** | Host keys exist in `/etc/ssh/` |

### CI/CD Workflows

- **`.github/workflows/ci.yml`**: Lint (shellcheck, yamllint, actionlint), dry-run test, mkosi build, QEMU boot, lab simulation
- **`.github/workflows/release.yml`**: Tagged release build, static verification, packaging, checksum, upload

## Termux-Specific Notes

- nftables and systemd are not available in Termux; Firewall and Services checks will FAIL
- The `etc/` directory is a local mock for static verification only (not tracked in git)
- Set `CHAINHUNTER_STATE_ROOT` and `CHAINHUNTER_LOCK_FILE` env vars for custom state paths
- All playbooks support `--dry-run` flag for safe testing without side effects
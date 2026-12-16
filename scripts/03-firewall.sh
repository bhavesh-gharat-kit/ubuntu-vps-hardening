#!/usr/bin/env bash
# 03-firewall.sh: UFW default-deny inbound; allow SSH, HTTP, HTTPS.
# Usage: sudo [ALLOW_SSH_FROM=<ip>] [SSH_PORT=22] bash 03-firewall.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
SSH_PORT="${SSH_PORT:-22}"

ufw --force reset >/dev/null
ufw default deny incoming
ufw default allow outgoing

if [[ -n "${ALLOW_SSH_FROM:-}" ]]; then
  ufw allow from "$ALLOW_SSH_FROM" to any port "$SSH_PORT" proto tcp comment 'SSH trusted IP'
else
  ufw limit "$SSH_PORT"/tcp comment 'SSH rate-limited'
fi
ufw allow 80/tcp comment 'HTTP'
ufw allow 443/tcp comment 'HTTPS'

ufw --force enable
ufw status verbose

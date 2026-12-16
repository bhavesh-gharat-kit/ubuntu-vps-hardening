#!/usr/bin/env bash
# 04-fail2ban.sh: install jail.local and enable fail2ban.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
install -m 644 "$HERE/../configs/jail.local" /etc/fail2ban/jail.local
systemctl enable --now fail2ban
systemctl restart fail2ban
fail2ban-client status sshd

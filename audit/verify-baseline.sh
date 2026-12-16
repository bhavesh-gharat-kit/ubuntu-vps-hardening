#!/usr/bin/env bash
# verify-baseline.sh: PASS/FAIL for each hardening control. Read-only. Run as root.
set -uo pipefail
[[ $EUID -eq 0 ]] || { echo "Run as root (sshd -T and ufw need it)." >&2; exit 2; }
fail=0
chk() { # name, command
  if eval "$2" >/dev/null 2>&1; then echo "[PASS] $1"; else echo "[FAIL] $1"; fail=$((fail+1)); fi
}
sshd_val() { sshd -T 2>/dev/null | awk -v k="$1" '$1==k{print $2}'; }
# Listeners on a port that are not loopback
public_listen() { ss -H -ltn | awk '{print $4}' | grep -E ":$1$" | grep -vE '^(127[.]0[.]0[.]1|[[]::1[]])'; }

chk "SSH: root login disabled"           '[[ "$(sshd_val permitrootlogin)" == "no" ]]'
chk "SSH: password auth disabled"        '[[ "$(sshd_val passwordauthentication)" == "no" ]]'
chk "SSH: keyboard-interactive disabled" '[[ "$(sshd_val kbdinteractiveauthentication)" == "no" ]]'
chk "SSH: pubkey auth enabled"           '[[ "$(sshd_val pubkeyauthentication)" == "yes" ]]'
chk "SSH: ssh-rsa (SHA-1) not accepted"  '! sshd -T | grep -E "^pubkeyacceptedalgorithms" | grep -qE "(^|,| )ssh-rsa(,| |$)"'
chk "SSH: AllowUsers set"                'sshd -T | grep -q "^allowusers"'
chk "UFW: active"                        'ufw status | grep -q "Status: active"'
chk "UFW: default deny incoming"         'ufw status verbose | grep -q "deny (incoming)"'
chk "fail2ban: running"                  'systemctl is-active --quiet fail2ban'
chk "fail2ban: sshd jail enabled"        'fail2ban-client status | grep -q sshd'
chk "unattended-upgrades enabled"        'systemctl is-enabled --quiet unattended-upgrades'
chk "Nginx: server_tokens off (if installed)" '! command -v nginx >/dev/null || nginx -T 2>/dev/null | grep -q "server_tokens off"'
chk "MySQL/MariaDB not public (if running)"   '! public_listen 3306 | grep -q .'
chk "MongoDB not public (if running)"         '! public_listen 27017 | grep -q .'
chk "root has no authorized_keys"        '[[ ! -s /root/.ssh/authorized_keys ]]'

echo; echo "Failed checks: $fail"
exit $(( fail > 0 ))

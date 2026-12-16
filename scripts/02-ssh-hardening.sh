#!/usr/bin/env bash
# 02-ssh-hardening.sh: key-only SSH, no root login.
# Usage: sudo ADMIN_USER=deploy [SSH_PORT=22] bash 02-ssh-hardening.sh
# Safe by design: it refuses to continue unless the admin user already has an
# authorized_keys file, validates the new config with sshd -t, then reloads.
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
ADMIN_USER="${ADMIN_USER:?Set ADMIN_USER=<non-root sudo user>}"
SSH_PORT="${SSH_PORT:-22}"
HERE="$(cd "$(dirname "$0")" && pwd)"
CONF_SRC="$HERE/../configs/sshd_hardening.conf"
CONF_DST="/etc/ssh/sshd_config.d/99-hardening.conf"

id "$ADMIN_USER" >/dev/null 2>&1 || { echo "User $ADMIN_USER does not exist. Create it first: adduser $ADMIN_USER && usermod -aG sudo $ADMIN_USER" >&2; exit 1; }
AK="/home/$ADMIN_USER/.ssh/authorized_keys"
[[ -s "$AK" ]] || { echo "$AK is missing or empty. Install your PUBLIC key first, or you will be locked out." >&2; exit 1; }
chmod 700 "/home/$ADMIN_USER/.ssh"; chmod 600 "$AK"; chown -R "$ADMIN_USER:$ADMIN_USER" "/home/$ADMIN_USER/.ssh"

# Ubuntu includes sshd_config.d/*.conf; the first value read wins, and 99- sorts last.
# Cloud images may ship 50-cloud-init.conf that re-enables passwords, so remove any
# PasswordAuthentication override from earlier drop-ins.
for f in /etc/ssh/sshd_config.d/*.conf; do
  [[ "$f" == "$CONF_DST" ]] && continue
  sed -i -E 's/^[[:space:]]*(PasswordAuthentication|PermitRootLogin|KbdInteractiveAuthentication)[[:space:]].*/# disabled by 02-ssh-hardening.sh: &/' "$f" 2>/dev/null || true
done
sed -e "s/@ADMIN_USER@/$ADMIN_USER/g" -e "s/@SSH_PORT@/$SSH_PORT/g" "$CONF_SRC" > "$CONF_DST"
chmod 644 "$CONF_DST"

sshd -t || { echo "sshd config test failed, removing new file." >&2; rm -f "$CONF_DST"; exit 1; }
systemctl reload ssh 2>/dev/null || systemctl reload sshd

echo "SSH hardened. KEEP THIS SESSION OPEN and test a new login:"
echo "  ssh -p $SSH_PORT $ADMIN_USER@<server>"
echo "Effective settings:"
sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication|allowusers|port) '

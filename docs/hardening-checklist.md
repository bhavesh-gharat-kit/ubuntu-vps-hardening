# Hardening checklist

Use as a PR-style review for a new server. Each item names the script or command that proves it.

## Access
- [ ] Admin user exists, root SSH login disabled (`PermitRootLogin no`)
- [ ] `PasswordAuthentication no`, `KbdInteractiveAuthentication no`
- [ ] Only ed25519 / modern keys, `authorized_keys` reviewed (`audit/verify-baseline.sh`)
- [ ] `AllowUsers` limited to the admin user
- [ ] sudo requires authentication; no shared accounts

## Network
- [ ] `ufw status` shows default deny incoming
- [ ] Only 22 (optionally from one IP), 80, 443 open (`ss -tulpn` matches)
- [ ] Databases listen on 127.0.0.1 only
- [ ] Admin panels (phpMyAdmin, Webmin) not public, or behind VPN / IP allowlist

## Services
- [ ] fail2ban active with the `sshd` jail
- [ ] unattended-upgrades enabled for security
- [ ] Nginx: `server_tokens off`, TLS only, security headers, HTTP redirects to HTTPS
- [ ] App processes run as a non-root user (systemd unit or PM2 under that user)

## Data
- [ ] Code in Git; deploy from Git
- [ ] Database backups off-server, restore tested
- [ ] Secrets in environment files with mode 600, not in Git

## Detection
- [ ] `audit/ioc-hunt.sh` returns clean
- [ ] Alert on: new listeners, new files in `/etc/cron.d`, changes to `authorized_keys`, sustained CPU

## Next steps (not yet in the baseline)
- [ ] auditd rules and central log shipping
- [ ] File integrity monitoring on web roots
- [ ] Secrets manager, per-server credentials
- [ ] WAF / rate limiting

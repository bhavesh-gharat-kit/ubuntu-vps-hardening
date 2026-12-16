# ubuntu-vps-hardening

A repeatable, auditable hardening baseline for Ubuntu 22.04 / 24.04 VPS servers, plus the incident runbook and indicators of compromise (IOCs) from a real multi-server compromise I handled in December 2025.

I use this baseline on 10+ production VPS servers (Next.js, MERN, PHP and Python apps behind Nginx).

> Everything here is sanitized: no real IP addresses, hostnames, keys, domains or client names.

## Why this exists

In December 2025, five production Ubuntu VPS servers I manage were compromised: an XMRig cryptominer, persistence through cron, a fake `dockerd` process, attacker-added SSH keys, and a ransom note left in a database. I investigated it myself, did not pay, rebuilt every server, restored code from GitHub and data from backups with zero data loss, and put every server on the baseline in this repo. Full write-up: [docs/incident-report.md](docs/incident-report.md).

## What the baseline enforces

| Layer | Control | File |
|---|---|---|
| Access | Non-root sudo user, SSH public-key only, root login off, password auth off, modern algorithms only | [configs/sshd_hardening.conf](configs/sshd_hardening.conf), [scripts/02-ssh-hardening.sh](scripts/02-ssh-hardening.sh) |
| Network | UFW default-deny inbound; allow only SSH (optionally from one trusted IP), 80, 443 | [scripts/03-firewall.sh](scripts/03-firewall.sh) |
| Brute force | fail2ban for sshd, with escalating bans | [configs/jail.local](configs/jail.local), [scripts/04-fail2ban.sh](scripts/04-fail2ban.sh) |
| Web | Nginx reverse proxy, TLS via Let's Encrypt, security headers, hidden version | [configs/nginx-security.conf](configs/nginx-security.conf) |
| Patching | unattended-upgrades for security updates | [scripts/05-auto-updates.sh](scripts/05-auto-updates.sh) |
| Data | Databases bound to localhost only, off-server backups | [docs/hardening-checklist.md](docs/hardening-checklist.md) |
| Detection | IOC hunt and baseline verification scripts (read-only) | [audit/ioc-hunt.sh](audit/ioc-hunt.sh), [audit/verify-baseline.sh](audit/verify-baseline.sh) |

## Quick start

Run on a fresh server as root. Read each script first; they are short on purpose.

```bash
git clone https://github.com/bhavesh-gharat-kit/ubuntu-vps-hardening.git
cd ubuntu-vps-hardening

sudo bash scripts/01-base-setup.sh
# Create your admin user and install your PUBLIC key BEFORE the next step:
sudo ADMIN_USER=deploy bash scripts/02-ssh-hardening.sh
# Open a SECOND terminal and confirm key login works before closing the first.
sudo ALLOW_SSH_FROM=203.0.113.10 bash scripts/03-firewall.sh   # omit to allow SSH from anywhere
sudo bash scripts/04-fail2ban.sh
sudo bash scripts/05-auto-updates.sh

sudo bash audit/verify-baseline.sh
```

`02-ssh-hardening.sh` refuses to run if the admin user has no `authorized_keys`, validates the config with `sshd -t`, and only then reloads sshd, so it cannot lock you out by accident.

## Verify and hunt

```bash
sudo bash audit/verify-baseline.sh   # PASS/FAIL per control
sudo bash audit/ioc-hunt.sh          # read-only checks for the IOCs from the incident
```

## Incident at a glance

- **Detected:** 8 Dec 2025, when a client project's data went missing and a ransom note appeared in a database.
- **Scope:** 5 production Ubuntu VPS servers.
- **Payload:** XMRig cryptominer, persistence in `/etc/cron.d`, a fake `dockerd` / `dockerd-daemon` process running from a web root, an unexpected listener, attacker-added SSH key, encrypted data and a ransom demand.
- **Decision:** no ransom paid. Servers were rebuilt, not cleaned.
- **Recovery:** code from GitHub, data from backups, zero data loss, about 5 days.
- **Outcome:** every server now runs this baseline.

## Lessons

1. Backups and Git are what make refusing a ransom possible.
2. Never trust a compromised host. Rebuild it.
3. Password-based root SSH must be off before the server touches the internet. On a rebuilt server I saw an external root password login within minutes of provisioning, before any app was deployed.
4. Internet-facing frameworks get exploited within hours of a CVE (React2Shell, CVE-2025-55182). Patch or mitigate immediately and do not run app processes as root.
5. Disguised processes (`dockerd` on a host without Docker) are found by comparing process, port and cron state against a known baseline. That is what the audit scripts do.

## Scope and limits

This is a baseline for single-purpose VPS servers, not a replacement for a full CIS benchmark or a SIEM. See the "Next steps" section of the checklist for what I would add (auditd, centralized logs, file integrity monitoring).

## License

MIT

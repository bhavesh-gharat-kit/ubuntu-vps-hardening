# Incident report: multi-server compromise (December 2025)

Sanitized post-incident write-up. IP addresses, hostnames, domains, keys and client names are removed or generalized.

## Summary

| Item | Detail |
|---|---|
| Detected | 8 Dec 2025 |
| Affected | 5 production Ubuntu VPS servers (Next.js, MERN, PHP projects) |
| Attack | React2Shell (CVE-2025-55182) is the attributed entry point for the Next.js apps; password-based root SSH was a second exposure found on a rebuilt server |
| Payload | XMRig cryptominer, cron persistence, masquerading `dockerd` processes, unknown listener, attacker SSH key, data encryption, ransom note |
| Ransom | Demanded in BTC. Not paid |
| Response | Investigated manually, rebuilt servers, restored code from GitHub and data from backups |
| Outcome | Zero data loss, recovery in about 5 days, baseline hardening applied to all servers |

## Timeline

| When | Event |
|---|---|
| Day 0 (8 Dec) | Live client projects go down. A project's database is empty and contains a new database named `READ_ME_TO_RESTORE_DATA` with a ransom note. |
| Day 0 | Checking the other servers shows 100% CPU and high I/O wait, unknown processes and cron entries. |
| Day 0 | Decision: do not pay, do not try to clean. Rebuild. Take backups of what is still intact first. |
| Day 0 onward | Servers reset. Fresh OS, app code from GitHub, databases from backups. |
| Day 0 (same day as the rebuild) | On one rebuilt server, auth logs show an external **password login as root** about one minute after the provisioning logins, then an unknown ed25519 key added to `authorized_keys` four minutes later. This showed that root password SSH was exposed independent of the app vulnerability. A ticket was raised with the hosting provider. |
| Day 1-5 | Baseline applied to every server (key-only SSH, UFW, fail2ban, Nginx + TLS). Services verified, backups confirmed. |

## Indicators of compromise

These are the patterns to hunt for. They are generic enough to reuse; hashes and addresses are intentionally left out.

| Type | Indicator |
|---|---|
| Process | Multiple `dockerd` processes on a host with no Docker installed; one binary named `dockerd-daemon` running from inside a web root as root, using sustained ~25% CPU and ~28% RAM |
| Files | Untracked executables `bot`, `dockerd`, `dockerd-daemon` in the project directory (found with `git status`) |
| Network | Unexpected listener on a high TCP port owned by the fake `dockerd` (`ss -tulpn`) |
| Persistence | Files named `syshelper` and `systemhelper` in `/etc/cron.d`, mode 700, created minutes after compromise |
| SSH | Unknown `ssh-ed25519` key in `/root/.ssh/authorized_keys` with the comment `administrator@CyberStrike`; `Accepted password for root` from an external address in `/var/log/auth.log` |
| Data | New database `READ_ME_TO_RESTORE_DATA` containing a `README` collection with the extortion note |
| Behavior | 100% CPU, high I/O wait, hidden directories under `/tmp` and `~/.cache` |

## How I investigated

1. Looked at what was running: `ps aux`, `ss -tulpn`, `systemctl list-units --type=service --state=running`.
2. Looked at persistence: `crontab -l`, `ls -al /etc/cron*`, `~/.bashrc`, systemd units.
3. Looked at files: `git status` in each project to find untracked files, `find` for recently modified files in web roots and `/tmp`.
4. Looked at access: `/var/log/auth.log`, `last`, `~/.ssh/authorized_keys`.
5. Looked at data: listed databases for anything not created by us.

Details: [runbook-incident-response.md](runbook-incident-response.md).

## Root cause analysis

- **Initial access (application):** Next.js apps on public servers running an affected React Server Components version (React2Shell, CVE-2025-55182) allowed remote code execution. App processes were reachable from the internet, and the fake `dockerd-daemon` binary ran as root from a web root.
- **Contributing:** password authentication for root over SSH, SSH reachable from any address, no fail2ban, no host firewall policy, and no alerting on CPU/IO spikes.
- **Why it spread to five servers:** the servers were set up by hand from the same procedure, so the same weaknesses existed everywhere.

I am deliberately separating what I observed (processes, files, logs) from what I infer (entry point). The auth-log evidence of password root logins is direct; the React2Shell link is based on the exposed Next.js apps and the timing of the public disclosure.

## What worked

- Git as the source of truth for code. Nothing had to be recovered from a compromised disk.
- Restorable backups taken before the incident.
- Deciding early not to clean, but to rebuild.

## What I changed

1. Baseline in this repo applied to every server: [../README.md](../README.md).
2. Password SSH and root login disabled; admin user with sudo.
3. App processes run as non-root users.
4. Databases bound to localhost.
5. Patch and mitigation process for framework CVEs.
6. Backups verified by restoring them.

## What I would add next

- Centralized logging and alerts for new listeners, new cron files, new `authorized_keys` entries and sustained CPU.
- auditd or a file-integrity tool on web roots.
- Per-server unique credentials and a secrets manager.
- A WAF or rate limiting in front of the apps.
- Automated monthly restore tests.

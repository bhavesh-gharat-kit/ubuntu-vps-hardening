#!/usr/bin/env bash
# ioc-hunt.sh: READ-ONLY checks for the indicators seen in the Dec 2025 incident.
# It changes nothing. Output: [OK] or [!!] per check. Run as root for full coverage.
set -uo pipefail
hits=0
ok()  { echo "[OK] $*"; }
bad() { echo "[!!] $*"; hits=$((hits+1)); }

# 1. Miner and fake dockerd processes
MINER_RE='xmrig|minerd|xmr-stak|[d]ockerd-daemon'
if ps aux | grep -Ei "$MINER_RE" | grep -v grep >/dev/null; then
  bad "Miner-like process names found"; ps aux | grep -Ei "$MINER_RE" | grep -v grep
else ok "No miner-like process names"; fi

if pgrep -x dockerd >/dev/null && ! command -v docker >/dev/null; then
  bad "dockerd is running but Docker is not installed (masquerading process)"
else ok "No masquerading dockerd"; fi

# 2. Listeners: show everything public that is not on the allowlist
ALLOW_PORTS="${ALLOW_PORTS:-22 80 443}"
extra=$(ss -H -tuln 2>/dev/null | awk -v allow="$ALLOW_PORTS" '
  BEGIN { n=split(allow,a," "); for(i=1;i<=n;i++) okp[a[i]]=1 }
  { addr=$5; port=addr; sub(/.*:/,"",port);
    if (addr ~ /^127[.]/ || addr ~ /^[[]::1[]]/ || addr ~ /^::1/ || addr ~ /%lo:/) next;
    if (!(port in okp)) print $1, addr }')
if [[ -n "$extra" ]]; then bad "Unexpected public listeners (proto addr):"; echo "$extra"; else ok "Only allowed public ports listening ($ALLOW_PORTS)"; fi

# 3. Persistence: cron
if ls /etc/cron.d 2>/dev/null | grep -Ei '^(syshelper|systemhelper)$' >/dev/null; then
  bad "Known malicious cron.d filenames present"
else ok "No known malicious cron.d names"; fi
recent_cron=$(find /etc/cron.d /etc/cron.hourly /etc/cron.daily /var/spool/cron -type f -mtime -7 2>/dev/null)
if [[ -n "$recent_cron" ]]; then bad "Cron files modified in last 7 days (review):"; echo "$recent_cron"; else ok "No recently modified cron files"; fi

# 4. SSH: unexpected keys and password logins
for f in /root/.ssh/authorized_keys /home/*/.ssh/authorized_keys; do
  [[ -f "$f" ]] || continue
  if grep -Ei 'CyberStrike' "$f" >/dev/null; then bad "Known attacker key comment in $f"; fi
done
if [[ -s /root/.ssh/authorized_keys ]]; then bad "root has authorized_keys (review; should be empty with PermitRootLogin no)"; else ok "root has no authorized_keys"; fi
if [[ -r /var/log/auth.log ]] && grep -E 'Accepted password' /var/log/auth.log >/dev/null; then
  bad "Password logins in auth.log (should be none after hardening):"; grep -E 'Accepted password' /var/log/auth.log | tail -5
else ok "No password logins in auth.log"; fi

# 5. Suspicious files
sus=$(find /tmp /var/tmp /dev/shm -type f -executable -mtime -7 2>/dev/null | head -20)
if [[ -n "$sus" ]]; then bad "Recent executables in temp dirs:"; echo "$sus"; else ok "No recent executables in temp dirs"; fi
for d in /var/www/*/; do
  [[ -d "$d/.git" ]] || continue
  u=$(git -C "$d" status --porcelain 2>/dev/null | grep -E '^[?][?] (bot|dockerd|dockerd-daemon)$')
  if [[ -n "$u" ]]; then bad "Known malicious untracked files in $d: $u"; fi
done

# 6. Load check
load=$(awk '{print int($1)}' /proc/loadavg); cpus=$(nproc)
if (( load > cpus )); then bad "Load average ($load) above CPU count ($cpus)"; else ok "Load average normal"; fi

# 7. Ransom-note database (MongoDB), if the client is installed
if command -v mongosh >/dev/null && mongosh --quiet --eval 'db.adminCommand({listDatabases:1}).databases.map(d=>d.name).join(",")' 2>/dev/null | grep -q 'READ_ME_TO_RESTORE_DATA'; then
  bad "MongoDB ransom-note database present"
else ok "No ransom-note database detected (MongoDB check)"; fi

echo; echo "Findings: $hits"
exit $(( hits > 0 ))

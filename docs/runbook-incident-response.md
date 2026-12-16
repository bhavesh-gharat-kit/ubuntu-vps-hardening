# Incident response runbook: suspected VPS compromise

Short, ordered, copy-paste friendly. Assumes Ubuntu and root or sudo.

## 0. Principles
- Assume the host is untrusted. Plan to rebuild, not clean.
- Preserve evidence before you change things.
- Do not pay a ransom. Do not engage with the attacker's channels.
- Write down times and commands as you go.

## 1. Contain
```bash
# Cut inbound except your SSH while you investigate
sudo ufw default deny incoming && sudo ufw allow OpenSSH && sudo ufw --force enable
# Take the app offline if it is the entry point
sudo systemctl stop nginx
```

## 2. Preserve evidence
```bash
mkdir -p ~/ir && cd ~/ir
ps auxf > ps.txt
ss -tulpn > listeners.txt
last -a > last.txt
sudo cp /var/log/auth.log* . 2>/dev/null
sudo crontab -l > root-cron.txt 2>&1
ls -al /etc/cron* > cron-dirs.txt
sudo cat /root/.ssh/authorized_keys > root-authkeys.txt 2>&1
```
Also take a provider snapshot if available.

## 3. Triage (what to look for)
```bash
ps aux --sort=-%cpu | head                 # unknown, high-CPU processes
ps aux | grep -Ei 'xmr|miner|dockerd'      # miners and fake dockerd (check Docker is really installed)
ss -tulpn                                  # listeners you did not create
ls -al /etc/cron.d /etc/cron.* ; crontab -l   # new cron files
find /tmp /var/tmp /dev/shm -type f -mtime -3 -ls
cd /var/www/<site> && git status           # untracked executables
grep 'Accepted' /var/log/auth.log | tail -50   # who logged in and how
cat ~/.ssh/authorized_keys                 # keys you do not recognize
```
Databases: list them and look for names you did not create (ransom notes are often a new database).

## 4. Decide
Any root-level compromise, miner, or unknown key means rebuild. Do not spend time cleaning.

## 5. Recover
1. Reset or reprovision the server from a clean image.
2. Apply the baseline from this repo before deploying anything.
3. Restore code from Git, data from backup. Restore into a fresh database; do not reuse the old one.
4. Rotate every secret that lived on the host: SSH keys, DB passwords, API keys, tokens, .env values.
5. Verify with `audit/verify-baseline.sh` and `audit/ioc-hunt.sh`.

## 6. After
- Patch or mitigate the vulnerable component (framework CVE) everywhere it is deployed.
- Write the incident report: timeline, IOCs, root cause, changes made.
- Add detection for what you found (listeners, cron, authorized_keys, CPU).

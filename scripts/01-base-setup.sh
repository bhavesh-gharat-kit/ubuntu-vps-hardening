#!/usr/bin/env bash
# 01-base-setup.sh: update the system and install baseline packages.
# Run as root on a fresh Ubuntu 22.04/24.04 server.
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get upgrade -y
apt-get install -y curl wget git ufw fail2ban unattended-upgrades \\
  htop unzip ca-certificates apt-listchanges

timedatectl set-timezone "${TZ_NAME:-UTC}"
echo "Base setup done. Next: create an admin user, install your PUBLIC key, run 02-ssh-hardening.sh."

#!/bin/bash
# ============================================================
# DEBTORA CZ — Hetzner VPS First-Time Setup
# Run as root on a fresh Ubuntu 24.04 server
# Usage: bash server-setup.sh
# ============================================================

set -e

echo "=== DEBTORA CZ Server Setup ==="
echo "This script installs Docker, creates a deploy user, and configures the firewall."
echo ""

# ─── Update system ───────────────────────────────────────────
apt-get update -y && apt-get upgrade -y

# ─── Install Docker ──────────────────────────────────────────
apt-get install -y ca-certificates curl gnupg ufw git
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  > /etc/apt/sources.list.d/docker.list
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# ─── Create deploy user ──────────────────────────────────────
if ! id "deploy" &>/dev/null; then
  useradd -m -s /bin/bash deploy
  usermod -aG docker deploy
  echo "Created user 'deploy' — set a password with: passwd deploy"
fi

# ─── Configure firewall ──────────────────────────────────────
ufw default deny incoming
ufw default allow outgoing
ufw allow ssh
ufw allow 80/tcp
ufw allow 443/tcp
# MinIO console on 9001 — only allow from your IP (optional)
# ufw allow from YOUR_IP to any port 9001
ufw --force enable

echo ""
echo "=== Setup complete! ==="
echo ""
echo "Next steps:"
echo "  1. Switch to deploy user:  su - deploy"
echo "  2. Clone your repo:        git clone https://github.com/ba-netizen/debtora-hetzner.git"
echo "  3. Enter project dir:      cd debtora-hetzner"
echo "  4. Create .env:            nano .env   (paste your .env contents)"
echo "  5. Start services:         docker compose up -d"
echo "  6. Check logs:             docker compose logs -f"
echo ""
echo "Your server IP: $(curl -s ifconfig.me)"

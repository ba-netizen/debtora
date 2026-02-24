#!/bin/bash
# ============================================================
# DEBTORA CZ — Deploy / Update Script
# Run from the project directory as the deploy user
# Usage: bash scripts/deploy.sh
# ============================================================

set -e

echo "=== DEBTORA CZ Deploy ==="
echo "Pulling latest code and restarting services..."
echo ""

# Pull latest code
git pull origin main

# Rebuild and restart (zero-downtime rolling restart)
docker compose pull           # update base images if needed
docker compose up -d --build  # rebuild api image, restart changed services

# Show status
echo ""
echo "=== Container status ==="
docker compose ps

echo ""
echo "=== Recent logs (last 20 lines) ==="
docker compose logs --tail=20

echo ""
echo "Deploy complete!"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'for f in database/seeders/PermissionTypeSeeder.php Modules/Wallet/feature.json; do echo "=== $f ==="; if [ -f /app/base112/server/$f ]; then diff -u /app/base112/server/$f /app/$f | head -25; wc -l /app/base112/server/$f /app/$f; else echo "tidak ada salinan asli"; fi; done'
echo "DIAG_SELESAI"

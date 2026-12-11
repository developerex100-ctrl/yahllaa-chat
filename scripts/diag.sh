#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'php artisan list 2>/dev/null | grep -iE "feature|module" | head -8'
echo "=== feature:verify ==="
docker exec "$C" sh -c 'php artisan feature:verify 2>&1 | head -25'
echo "DIAG_SELESAI"

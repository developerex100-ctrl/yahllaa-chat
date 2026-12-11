#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== rute admin vip ==="
docker exec "$C" sh -c 'php artisan route:list --path=admin 2>/dev/null | grep -i "vip" | head -14'
echo "=== admin.php modul Vip ==="
docker exec "$C" sh -c 'head -30 Modules/Vip/Routes/admin.php'
echo "=== provider memuat admin ==="
docker exec "$C" sh -c 'grep -n "admin.php\|Routes/" Modules/Vip/Providers/VipServiceProvider.php'
echo "DIAG_SELESAI"

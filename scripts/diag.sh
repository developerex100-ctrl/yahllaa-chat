#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== galat VIP di laravel.log ==="
docker exec "$C" sh -c 'ls -la storage/logs/*.log 2>/dev/null | tail -3; grep -n "VipCenter\|vip-levels\|vip-dedicate" storage/logs/laravel.log 2>/dev/null | tail -5'
echo "=== 30 baris galat terakhir ==="
docker exec "$C" sh -c 'tail -400 storage/logs/laravel.log 2>/dev/null | grep -E "^\[[0-9]{4}" | tail -6 | cut -c1-260'
echo "DIAG_SELESAI"

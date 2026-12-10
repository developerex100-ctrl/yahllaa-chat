#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'tail -n 400 storage/logs/laravel.log 2>/dev/null | grep -E "ERROR|CRITICAL|Exception" | tail -6 | cut -c1-230'
echo "=== rute party/rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=api 2>/dev/null | grep -iE "party|room" | head -12'
echo "DIAG_SELESAI"

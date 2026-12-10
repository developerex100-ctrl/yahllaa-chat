#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%F).log; echo "berkas: $f"; grep -n "VipCenter\|vip-levels" "$f" 2>/dev/null | tail -3 | cut -c1-200; echo "=== 6 galat terakhir ==="; grep -E "^\[[0-9]{4}" "$f" 2>/dev/null | tail -6 | cut -c1-300'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "jam server sekarang: $(date '+%H:%M:%S')"
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%Y-%m-%d).log; echo "error terakhir:"; grep -h "production.ERROR" "$f" | tail -3 | cut -c1-120; echo "---jumlah error 5 menit terakhir (UTC):"; for m in 0 1 2 3 4; do t=$(date -u -d "-$m min" "+%Y-%m-%d %H:%M"); grep -c "^\[$t" "$f"; done | paste -sd+ | bc'
echo "DIAG_SELESAI"

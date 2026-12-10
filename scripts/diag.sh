#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'f=storage/logs/laravel-2026-12-10.log; awk "/production.ERROR/{n=NR} END{print n}" "$f"' > /tmp/ln.txt 2>/dev/null
docker exec "$C" sh -c 'f=storage/logs/laravel-2026-12-10.log; grep -n "production.ERROR" "$f" | tail -3 | cut -c1-260'
echo "=== awal blok error terakhir ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-2026-12-10.log; awk "/production.ERROR/{n=NR} {a[NR]=\$0} END{for(i=n;i<n+14;i++) if(a[i]!=\"\") print substr(a[i],1,280)}" "$f"'
echo "DIAG_SELESAI"

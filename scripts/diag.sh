#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'f=storage/logs/laravel-2026-12-10.log; grep -n "production.ERROR" "$f" | tail -4 | cut -c1-300'
echo "=== jejak 8 baris pertama blok terakhir ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-2026-12-10.log; awk "/production.ERROR/{n=NR} {a[NR]=\$0} END{for(i=n;i<n+9;i++) if(a[i]!=\"\") print substr(a[i],1,260)}" "$f"'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'ls -lt storage/logs | head -5'
echo "=== 40 baris terakhir log terbaru ==="
docker exec "$C" sh -c 'f=$(ls -t storage/logs/*.log 2>/dev/null | head -1); echo "berkas: $f"; tail -n 40 "$f" | grep -vE "^\s*$" | cut -c1-300'
echo "DIAG_SELESAI"

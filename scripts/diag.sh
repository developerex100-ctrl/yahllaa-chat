#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'f=$(ls -t storage/logs/laravel*.log | head -1); echo "HASIL error terakhir:"; grep -nE "^\[20[0-9-]+ [0-9:]+\] [a-z]+\.ERROR" "$f" | tail -5 | cut -c1-300'
echo "DIAG_SELESAI"

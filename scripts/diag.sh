#!/usr/bin/env bash
set -u
echo "=== log caddy yang menyebut vip (30 menit terakhir) ==="
docker logs --since 40m appgo-caddy-1 2>&1 | grep -i "vip" | tail -12 | cut -c1-190
echo "=== log appgo-app (akses) ==="
docker logs --since 40m appgo-appgo-app-1 2>&1 | grep -i "vip" | tail -8 | cut -c1-190
echo "DIAG_SELESAI"

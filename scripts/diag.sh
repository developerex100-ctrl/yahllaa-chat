#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== reload octane ==="
docker exec "$C" sh -c 'php artisan octane:reload 2>&1 | tail -3'
sleep 8
echo "=== internal setelah reload ==="
for u in /admin/vip-levels /admin/vip-wares /admin/badges /api/v1/vip; do
  echo "$u -> $(docker exec "$C" sh -c "curl -s -o /dev/null -w '%{http_code}' -m 6 http://127.0.0.1:8000$u")"
done
echo "=== publik setelah reload ==="
for u in /admin/vip-levels /admin/vip-wares /api/v1/vip; do
  echo "$u -> $(curl -s -o /dev/null -w '%{http_code}' -m 8 "https://api.yahllaachat.my.id$u")"
done
echo "DIAG_SELESAI"

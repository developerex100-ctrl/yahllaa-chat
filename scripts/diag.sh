#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== feature:catalogue voice_rooms --sign ==="
docker exec "$C" sh -c 'php artisan feature:catalogue voice_rooms --sign 2>&1 | tail -8'
echo "=== muat ulang registry ==="
docker exec "$C" sh -c 'php artisan feature:clear >/dev/null 2>&1; php artisan feature:cache 2>&1 | tail -4; php artisan cache:clear >/dev/null 2>&1'
echo "=== status modul ==="
docker exec "$C" sh -c 'php artisan module:list 2>/dev/null | grep -iE "voicerooms|emoji|music" | head -4'
echo "=== rute rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=rooms 2>/dev/null | tail -3'
echo "DIAG_SELESAI"

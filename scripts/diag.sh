#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== buat pasangan kunci pemilik ==="
docker exec "$C" sh -c 'mkdir -p /app/storage/keys && php artisan feature:local-key /app/storage/keys/local-signing.key 2>&1 | tail -4'
echo "=== tanda tangan lokal voice_rooms ==="
docker exec "$C" sh -c 'FEATURE_LOCAL_SIGNING_KEY=/app/storage/keys/local-signing.key php artisan feature:catalogue voice_rooms --sign-local 2>&1 | tail -5'
echo "=== registry ulang ==="
docker exec "$C" sh -c 'php artisan feature:clear >/dev/null 2>&1; php artisan feature:cache 2>&1 | tail -3; php artisan cache:clear >/dev/null 2>&1'
docker exec "$C" sh -c 'php artisan module:list 2>/dev/null | grep -iE "voicerooms|emoji|music" | head -4'
echo "=== rute rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=rooms 2>/dev/null | tail -3'
echo "DIAG_SELESAI"

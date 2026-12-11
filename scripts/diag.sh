#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== kunci pemilik ==="
docker exec "$C" sh -c 'ls -1 app/Features/signing-local.pub 2>/dev/null || echo "belum ada kunci lokal"'
docker exec "$C" sh -c 'printenv FEATURE_LOCAL_SIGNING_KEY 2>/dev/null | cut -c1-12'
echo "=== tanda tangan lokal voice_rooms ==="
docker exec "$C" sh -c 'php artisan feature:catalogue voice_rooms --sign-local 2>&1 | tail -6'
echo "=== registry ulang ==="
docker exec "$C" sh -c 'php artisan feature:clear >/dev/null 2>&1; php artisan feature:cache 2>&1 | tail -3; php artisan cache:clear >/dev/null 2>&1'
docker exec "$C" sh -c 'php artisan module:list 2>/dev/null | grep -iE "voicerooms|emoji|music" | head -4'
echo "=== rute rooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=rooms 2>/dev/null | tail -3'
echo "DIAG_SELESAI"

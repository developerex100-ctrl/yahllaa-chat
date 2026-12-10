#!/usr/bin/env bash
# Baca-saja: kenapa module Badges belum terbaca (lewat artisan, bukan php -r).
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }

echo "=== 1. modules_statuses.json ==="
docker exec "$C" sh -c 'cat /app/modules_statuses.json'

echo "=== 2. module:list ==="
docker exec "$C" sh -c 'php artisan module:list 2>&1 | head -35'

echo "=== 3. feature:validate (feature.json semua modul) ==="
docker exec "$C" sh -c 'php artisan feature:validate 2>&1 | tail -25'

echo "=== 4. migrate:status (tail) ==="
docker exec "$C" sh -c 'php artisan migrate:status 2>&1 | tail -12'

echo "=== 5. tabel badges di database ==="
docker exec "$C" sh -c 'php artisan db:table badges 2>&1 | head -5'

echo "=== 6. log: baris soal Badges/feature ==="
docker exec "$C" sh -c 'tail -n 600 storage/logs/laravel.log 2>/dev/null | grep -iE "badge|refus|feature" | tail -12'

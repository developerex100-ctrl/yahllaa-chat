#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== berkas modul VoiceRooms di server ==="
docker exec "$C" sh -c 'ls Modules/VoiceRooms 2>/dev/null | head -8; echo "-- Routes:"; ls Modules/VoiceRooms/Routes 2>/dev/null'
echo "=== rute khas VoiceRooms ==="
docker exec "$C" sh -c 'php artisan route:list --path=api 2>/dev/null | grep -cE "check-room|ranking/one-room|change-room-effect"'
docker exec "$C" sh -c 'php artisan route:list --path=api 2>/dev/null | grep -E "check-room|one-room|change-room-effect" | head -4'
echo "=== modul apa saja yang rutenya termuat ==="
docker exec "$C" sh -c 'php artisan route:list --path=api 2>/dev/null | grep -oE "Modules\\\\\\\\.*Http" | sort -u | head -20'
echo "DIAG_SELESAI"

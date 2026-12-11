#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'ls Modules/VoiceRooms/Providers 2>/dev/null; echo "--- sintaks:"; php -l Modules/VoiceRooms/Routes/api.php 2>&1 | tail -2; php -l Modules/VoiceRooms/Providers/VoiceRoomsServiceProvider.php 2>&1 | tail -2'
echo "=== baris pemuat rute di provider ==="
docker exec "$C" sh -c 'grep -n "Routes\|loadRoutes\|route" Modules/VoiceRooms/Providers/VoiceRoomsServiceProvider.php 2>/dev/null | head -8'
echo "=== log menyebut VoiceRooms ==="
docker exec "$C" sh -c 'grep -h "VoiceRooms" storage/logs/laravel-2026-12-10.log 2>/dev/null | tail -2 | cut -c1-240'
echo "DIAG_SELESAI"

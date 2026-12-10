#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== module RoomTarget ==="
docker exec "$C" sh -c 'ls -d /app/Modules/RoomTarget 2>/dev/null || echo "folder RoomTarget TIDAK ADA"; php artisan module:list 2>/dev/null | grep -i roomtarget || echo "RoomTarget tidak terdaftar di loader"'
echo "=== tabel salary ==="
docker exec "$C" sh -c 'php artisan tinker --execute="foreach([\"room_target_earnings\",\"room_salaries\",\"f_room_target__earnings\"] as \$t){ echo \$t.\": \".(Schema::hasTable(\$t)?\"ada\":\"tidak\").PHP_EOL; }" 2>&1 | tail -4'
echo "=== galat VIP setelah perbaikan (14:14+) ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%F).log; grep -c "VipCenter" "$f" 2>/dev/null || echo 0'
echo "=== galat lain hari ini (jenis) ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%F).log; grep -oE "\"type\":\"[A-Za-z]+\"|ERROR: [A-Za-z\\\\ ]+not found" "$f" 2>/dev/null | sort | uniq -c | sort -rn | head -6'
echo "DIAG_SELESAI"

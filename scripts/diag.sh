#!/bin/sh
# Diagnosa baca-saja: fitur seller/reseller di server.
C=appgo-appgo-app-1

echo "== rute seller/reseller =="
docker exec $C sh -c "php artisan route:list --json 2>/dev/null | tr '{' '\n' | grep -iE 'sell|resell' | head -12"

echo "== modul aktif =="
docker exec $C sh -c "cat /app/storage/app/modules_statuses.json 2>/dev/null | head -c 700"

echo "== tabel seller/agency =="
docker exec $C php artisan tinker --execute="foreach (DB::select('SHOW TABLES') as \$r) { \$a = (array) \$r; \$n = reset(\$a); if (preg_match('/sell|resell|agency|mall/i', \$n)) echo \$n, PHP_EOL; }" 2>/dev/null

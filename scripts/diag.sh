#!/bin/sh
# Diagnosa baca-saja: apakah fitur seller hidup.
C=appgo-appgo-app-1
run() { docker exec $C php artisan tinker --execute="$1" 2>/dev/null; }

echo "== sakelar app_features seller =="
run "foreach (DB::table('app_features')->where('slug','seller')->get() as \$r) { \$a=(array)\$r; echo substr(json_encode(\$a),0,160), PHP_EOL; }"

echo "== rute api/seller =="
docker exec $C sh -c "php artisan route:list 2>/dev/null | grep -i 'seller' | head -6"

echo "== uji endpoint =="
docker exec $C sh -c "curl -s -o /dev/null -w 'list %{http_code}\n' http://127.0.0.1/api/seller/list; curl -s -o /dev/null -w 'status %{http_code}\n' http://127.0.0.1/api/seller/status"

echo "== menu panel =="
docker exec $C sh -c "grep -rni 'seller' /app/app/Admin 2>/dev/null | head -5"

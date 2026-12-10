#!/bin/sh
# Diagnosa baca-saja: fitur seller koin.
C=appgo-appgo-app-1
run() { docker exec $C php artisan tinker --execute="$1" 2>/dev/null; }

echo "== modul pemilik coin_seller =="
docker exec $C sh -c "grep -rl 'coin_seller' /app/Modules --include=*.php 2>/dev/null | head -8"

echo "== jumlah data =="
run "echo 'penjual: '.DB::table('coin_sellers')->count().' | transaksi: '.DB::table('coin_seller_txns')->count();"

echo "== penjual terdaftar =="
run "foreach (DB::table('coin_sellers')->orderByDesc('id')->limit(5)->get() as \$r) { \$a=(array)\$r; echo substr(json_encode(\$a),0,180), PHP_EOL; }"

echo "== transaksi terakhir =="
run "foreach (DB::table('coin_seller_txns')->orderByDesc('id')->limit(3)->get() as \$r) { \$a=(array)\$r; echo substr(json_encode(\$a),0,180), PHP_EOL; }"

echo "== rute seller =="
docker exec $C sh -c "php artisan route:list 2>/dev/null | grep -iE 'seller|sells' | head -8"

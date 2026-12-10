#!/usr/bin/env bash
# Baca-saja: kenapa module Badges belum terbaca.
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }

echo "=== 1. saklar modul (file yang dibaca loader) ==="
docker exec "$C" php -r 'echo "statuses-file: ".config("modules.activators.file.statuses-file").PHP_EOL; $f=config("modules.activators.file.statuses-file"); echo "ada: ".(is_file($f)?"ya":"TIDAK").PHP_EOL; if(is_file($f)){$m=json_decode((string)file_get_contents($f),true); echo "Badges: ".var_export($m["Badges"]??null,true).PHP_EOL; echo "jumlah modul: ".count((array)$m).PHP_EOL;}'

echo "=== 2. folder module di container ==="
docker exec "$C" sh -c 'ls -1 Modules | wc -l; ls -1 Modules | grep -i badge; ls Modules/Badges 2>/dev/null; ls Modules/Badges/Providers 2>/dev/null'

echo "=== 3. provider terbaca? ==="
docker exec "$C" php -r '$p="Modules\\Badges\\Providers\\BadgesServiceProvider"; echo class_exists($p)?"class OK":"class TIDAK ADA"; PHP_EOL; echo "provider terdaftar: ".(array_key_exists($p, app()->getLoadedProviders())?"ya":"tidak").PHP_EOL;'

echo "=== 4. FeatureRegistry menolak module ini? ==="
docker exec "$C" php -r '$r=app(\App\Features\FeatureRegistry::class); if(method_exists($r,"failed")){ $f=$r->failed(); echo "failed: ".json_encode(is_array($f)?array_values(array_filter((array)$f, fn($k)=>is_string($k)&&stripos($k,"badge")!==false)):$f).PHP_EOL; } else { echo "tidak ada failed()".PHP_EOL; }' 2>&1 | tail -5

echo "=== 5. route lencana terdaftar? ==="
docker exec "$C" sh -c 'php artisan route:list --path=badge 2>&1 | head -20'

echo "=== 6. migrasi module ==="
docker exec "$C" sh -c 'php artisan migrate:status 2>&1 | grep -i badge | head'

echo "=== 7. tabel di database ==="
docker exec "$C" php -r 'foreach(["badges","badge_users"] as $t){ echo $t.": ".(Schema::hasTable($t)?"ADA":"tidak ada").PHP_EOL; }'

echo "=== 8. log terakhir soal Badges ==="
docker exec "$C" sh -c 'tail -n 400 storage/logs/laravel.log 2>/dev/null | grep -i "badge" | tail -8'

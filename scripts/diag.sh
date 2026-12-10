#!/usr/bin/env bash
# Baca-saja: menu & izin panel untuk module Badges (slug lencana).
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }

echo "=== 1. menu panel yang menyebut badge/lencana ==="
docker exec "$C" sh -c 'php artisan db:table admin_menu 2>/dev/null | head -3; php artisan tinker --execute="foreach (DB::table(\"admin_menu\")->where(\"uri\",\"like\",\"%badge%\")->orWhere(\"title\",\"like\",\"%badge%\")->orWhere(\"title\",\"like\",\"%lencana%\")->get([\"id\",\"parent_id\",\"title\",\"uri\"]) as \$r) { echo \$r->id.\" | \".\$r->parent_id.\" | \".\$r->title.\" | \".\$r->uri.PHP_EOL; }" 2>&1 | tail -8'

echo "=== 2. izin panel badges ==="
docker exec "$C" sh -c 'php artisan tinker --execute="echo DB::table(\"admin_permissions\")->where(\"slug\",\"like\",\"%badge%\")->count().\" izin badge\".PHP_EOL; echo DB::table(\"admin_roles\")->count().\" role\".PHP_EOL;" 2>&1 | tail -4'

echo "=== 3. feature registry: lencana terdaftar? ==="
docker exec "$C" sh -c 'php artisan tinker --execute="\$r=app(App\\Features\\FeatureRegistry::class); echo isset(\$r->all()[\"lencana\"]) ? \"lencana: terdaftar\".PHP_EOL : \"lencana: TIDAK\".PHP_EOL; echo \"failed: \".json_encode(\$r->failed()).PHP_EOL;" 2>&1 | tail -4'

echo "=== 4. tabel badges ==="
docker exec "$C" sh -c 'php artisan db:table badges 2>&1 | head -4'

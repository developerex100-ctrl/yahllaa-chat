#!/usr/bin/env bash
set -u
C="${CONTAINER:-appgo-appgo-app-1}"
docker inspect "$C" >/dev/null 2>&1 || { echo "container $C tidak ada"; exit 10; }
echo "=== menu badges ==="
docker exec "$C" sh -c 'php artisan tinker --execute="\$rows=DB::table(\"admin_menu\")->where(\"uri\",\"badges\")->orWhere(\"uri\",\"badge-users\")->get([\"id\",\"parent_id\",\"title\",\"uri\",\"permission\"]); echo \"baris: \".\$rows->count().PHP_EOL; foreach(\$rows as \$r){ echo \$r->id.\" | parent \".\$r->parent_id.\" | \".\$r->title.\" | \".\$r->uri.\" | \".\$r->permission.PHP_EOL; } \$sec=DB::table(\"admin_menu\")->where(\"parent_id\",0)->where(\"title\",\"Badges\")->first(); echo \"section: \".(\$sec? \$sec->id : \"tidak ada\").PHP_EOL;" 2>&1 | tail -6'
echo "=== izin badges ==="
docker exec "$C" sh -c 'php artisan tinker --execute="echo DB::table(\"admin_permissions\")->where(\"slug\",\"like\",\"%badges%\")->orWhere(\"slug\",\"like\",\"%badge-users%\")->count().\" izin\".PHP_EOL;" 2>&1 | tail -2'

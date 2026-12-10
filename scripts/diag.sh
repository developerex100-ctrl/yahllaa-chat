#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== module vip ==="
docker exec "$C" sh -c 'php artisan module:list 2>&1 | grep -i vip'
echo "=== tabel vip ==="
docker exec "$C" sh -c 'php artisan tinker --execute="foreach([\"vip_levels\",\"user_vips\"] as \$t){ echo \$t.\": \".(Schema::hasTable(\$t)?\"ada\":\"TIDAK ADA\").PHP_EOL; }" 2>&1 | tail -4'
echo "=== menu panel vip ==="
docker exec "$C" sh -c 'php artisan tinker --execute="foreach(DB::table(\"admin_menu\")->where(\"title\",\"like\",\"%VIP%\")->orWhere(\"uri\",\"like\",\"%vip%\")->get() as \$r){ echo \$r->id.\" p\".\$r->parent_id.\" \".\$r->title.\" uri=\".\$r->uri.PHP_EOL; }" 2>&1 | tail -8'
echo "=== izin vip ==="
docker exec "$C" sh -c 'php artisan tinker --execute="echo DB::table(\"admin_permissions\")->where(\"slug\",\"like\",\"%vip%\")->count();" 2>&1 | tail -2'
echo "=== route vip ==="
docker exec "$C" sh -c 'php artisan route:list 2>&1 | grep -ci vip'
echo "=== panggil dari dalam ==="
docker exec "$C" sh -c 'curl -s -o /dev/null -w "api/v2/vip -> %{http_code}\n" --max-time 20 http://127.0.0.1/api/v2/vip; curl -s -o /dev/null -w "admin/vip-levels -> %{http_code}\n" --max-time 20 http://127.0.0.1/admin/vip-levels; curl -s -o /dev/null -w "api/v2/badges -> %{http_code}\n" --max-time 20 http://127.0.0.1/api/v2/badges'
echo "=== galat terakhir ==="
docker logs "$C" --tail 200 2>&1 | grep -iE "fatal|uncaught|Cannot declare|VipCenter" | tail -6
echo "DIAG_SELESAI"

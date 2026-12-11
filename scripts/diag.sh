#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pq.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$sel = DB::table("admin_permissions")->where("slug","like","seller.%")->get();
echo "izin seller: ".count($sel)." | ditawarkan ".App\Admin\Support\BasePermissions::offered($sel)->count().PHP_EOL;
$vip = DB::table("admin_permissions")->where("category","Vip")->get();
echo "VIP: ".count($vip)." | ditawarkan ".App\Admin\Support\BasePermissions::offered($vip)->count().PHP_EOL;
foreach (App\Support\PermissionGroups::byCategory(App\Admin\Support\BasePermissions::offered($sel)) as $c => $g) { echo "  tab [".$c."]: ".implode(", ", $g->keys()->all()).PHP_EOL; }
P
php /tmp/pq.php 2>&1 | cut -c1-160 | head -8'
echo "DIAG_SELESAI"

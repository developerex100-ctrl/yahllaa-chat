#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/ps.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$sel = DB::table("admin_permissions")->where("slug","like","seller.%")->get();
$off = App\Admin\Support\BasePermissions::offered($sel);
echo "HASIL izin seller: ".count($sel)." | ditawarkan ".$off->count().PHP_EOL;
foreach (App\Support\PermissionGroups::byCategory($off) as $c => $g) { echo "  tab [".$c."]: ".implode(", ", $g->keys()->all()).PHP_EOL; }
$vip = DB::table("admin_permissions")->where("category","Vip")->get();
echo "HASIL VIP: ".count($vip)." | ditawarkan ".App\Admin\Support\BasePermissions::offered($vip)->count().PHP_EOL;
P
php /tmp/ps.php 2>&1 | cut -c1-160 | head -8'
echo "DIAG_SELESAI"

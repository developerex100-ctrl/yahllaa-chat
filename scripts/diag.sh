#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pk.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$rows = DB::table("admin_permissions")->where("category","Vip")->get();
$off = App\Admin\Support\BasePermissions::offered($rows);
echo "VIP: ".count($rows)." izin, ditawarkan ".$off->count().PHP_EOL;
foreach (App\Support\PermissionGroups::byCategory($off) as $cat => $g) { echo "  tab [".$cat."]: ".implode(", ", $g->keys()->all()).PHP_EOL; }
$sel = DB::table("admin_permissions")->where("slug","like","%sell%")->get();
echo "izin seller: ".count($sel).PHP_EOL;
foreach ($sel as $r) { echo "  ".$r->slug." | ".$r->name." | kat=".$r->category.PHP_EOL; }
echo "menu panel seller: ".DB::table("admin_menu")->where("uri","like","%sell%")->count().PHP_EOL;
P
php /tmp/pk.php 2>&1 | cut -c1-170 | head -14'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pv.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$all = DB::table("admin_permissions")->get();
$off = App\Admin\Support\BasePermissions::offered($all);
echo "HASIL total ".count($all)." | ditawarkan ".$off->count().PHP_EOL;
$vip = $all->where("category","Vip");
echo "  VIP: ".$vip->count()." | ditawarkan ".App\Admin\Support\BasePermissions::offered($vip)->count().PHP_EOL;
$sel = DB::table("admin_permissions")->where("slug","like","seller.%")->get();
echo "  seller: ".$sel->count()." | ditawarkan ".App\Admin\Support\BasePermissions::offered($sel)->count().PHP_EOL;
P
php /tmp/pv.php 2>&1 | cut -c1-150 | head -8'
echo "DIAG_SELESAI"

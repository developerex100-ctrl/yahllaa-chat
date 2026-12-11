#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pn.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
foreach ([["seller.browse","Browse sellers","GET","/admin/seller"],["seller.save","Save sellers","POST","/admin/seller"]] as [$slug,$name,$m,$path]) {
  if (! DB::table("admin_permissions")->where("slug",$slug)->exists()) {
    DB::table("admin_permissions")->insert(["name"=>$name,"slug"=>$slug,"http_method"=>$m,"http_path"=>$path,"category"=>"users","created_at"=>now(),"updated_at"=>now()]);
    echo "buat izin ".$slug.PHP_EOL;
  }
}
$rows = DB::table("admin_permissions")->where("slug","like","seller.%")->get();
echo "izin seller: ".count($rows)." | ditawarkan ".App\Admin\Support\BasePermissions::offered($rows)->count().PHP_EOL;
$vip = DB::table("admin_permissions")->where("category","Vip")->get();
echo "VIP: ".count($vip)." | ditawarkan ".App\Admin\Support\BasePermissions::offered($vip)->count().PHP_EOL;
P
php /tmp/pn.php 2>&1 | cut -c1-170 | head -10'
echo "DIAG_SELESAI"

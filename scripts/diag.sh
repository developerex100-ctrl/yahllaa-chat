#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pc.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "kolom category: ".(Schema::hasColumn("admin_permissions","category")?"ada":"tidak ada").PHP_EOL;
foreach (DB::table("admin_permissions")->where("slug","like","%vip%")->select("category")->groupBy("category")->get() as $r) {
  $c = $r->category;
  echo "  category=".($c === null || $c === "" ? "(kosong)" : $c)." jumlah=".DB::table("admin_permissions")->where("slug","like","%vip%")->where("category",$c)->count().PHP_EOL;
}
echo "role_categories vip: ".(DB::table("role_categories")->where("slug","vip")->exists()?"ada":"tidak ada").PHP_EOL;
P
php /tmp/pc.php 2>&1 | cut -c1-160 | tail -10'
echo "DIAG_SELESAI"

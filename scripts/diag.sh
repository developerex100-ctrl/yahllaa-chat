#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pd.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "nilai category persis:".PHP_EOL;
foreach (DB::table("admin_permissions")->where("slug","like","%vip%")->selectRaw("DISTINCT category")->pluck("category") as $c) {
  echo "  [".$c."] panjang=".strlen((string)$c).PHP_EOL;
}
echo "role_categories bertipe admin:".PHP_EOL;
foreach (DB::table("role_categories")->where("type","admin")->orderBy("sort")->get() as $r) {
  echo "  slug=[".$r->slug."] name=".$r->name.PHP_EOL;
}
P
php /tmp/pd.php 2>&1 | cut -c1-160 | tail -20'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/ph.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "role_categories mirip vip:".PHP_EOL;
foreach (DB::table("role_categories")->whereRaw("lower(slug) like ?", ["%vip%"])->orWhereRaw("lower(name_en) like ?", ["%vip%"])->get() as $r) {
  echo "  slug=[".$r->slug."] name_en=[".$r->name_en."] type=".$r->type." sort=".$r->sort.PHP_EOL;
}
echo "kategori izin yang ada (distinct):".PHP_EOL;
foreach (DB::table("admin_permissions")->selectRaw("category, count(*) c")->groupBy("category")->orderByDesc("c")->get() as $r) {
  echo "  [".$r->category."] = ".$r->c.PHP_EOL;
}
P
php /tmp/ph.php 2>&1 | cut -c1-160 | head -30'
echo "DIAG_SELESAI"

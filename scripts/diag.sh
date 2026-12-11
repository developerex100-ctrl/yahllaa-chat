#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pm.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$m = DB::table("admin_menu")->where("uri","seller")->first();
echo "menu seller: ".json_encode($m).PHP_EOL;
echo "izin seller.browse ada: ".(DB::table("admin_permissions")->where("slug","seller.browse")->exists()?"ya":"tidak").PHP_EOL;
echo "rute berisi seller:".PHP_EOL;
foreach (app("router")->getRoutes() as $r) {
  if (str_contains($r->uri(), "seller")) { echo "  ".implode("|", $r->methods())." ".$r->uri()." -> ".$r->getName().PHP_EOL; }
}
echo "kategori role mirip users:".PHP_EOL;
foreach (DB::table("role_categories")->whereRaw("lower(slug) like ?", ["%users%"])->get() as $c) { echo "  slug=[".$c->slug."]".PHP_EOL; }
P
php /tmp/pm.php 2>&1 | cut -c1-220 | head -18'
echo "DIAG_SELESAI"

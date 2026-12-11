#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pj.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$rows = DB::table("admin_permissions")->where("category","Vip")->get();
echo "VIP: ".count($rows)." izin, ditawarkan ".App\Admin\Support\BasePermissions::offered($rows)->count().PHP_EOL;
echo "fitur terpasang (folder => slug):".PHP_EOL;
foreach (glob(base_path("Modules/*/feature.json")) as $f) {
  $m = json_decode(file_get_contents($f), true) ?: [];
  echo "  ".basename(dirname($f))." => ".($m["slug"] ?? "-").PHP_EOL;
}
echo "izin ber-slug seller:".PHP_EOL;
$owners = App\Admin\Support\BasePermissions::owners();
foreach (DB::table("admin_permissions")->where("slug","like","%seller%")->get() as $r) {
  echo "  ".$r->slug." | kat=".$r->category." | pemilik=".(isset($owners[$r->slug]) ? implode(",", $owners[$r->slug]) : "-").PHP_EOL;
}
P
php /tmp/pj.php 2>&1 | cut -c1-170 | head -40'
echo "DIAG_SELESAI"

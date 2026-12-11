#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wl.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
echo "ware per tipe di Store:".PHP_EOL;
foreach (DB::table("wares")->selectRaw("type, count(*) as n")->groupBy("type")->orderBy("type")->get() as $r) {
  echo "  tipe ".$r->type." = ".$r->n." ware".PHP_EOL;
}
echo "tipe 10 (VIP icon) ada: ".DB::table("wares")->where("type", 10)->count().PHP_EOL;
echo "level VIP: ".DB::table("vip_levels")->count()." | nomor: ".implode(",", DB::table("vip_levels")->orderBy("number")->pluck("number")->all()).PHP_EOL;
P
php /tmp/wl.php 2>&1 | tail -16'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pw2.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "total izin: ".DB::table("admin_permissions")->count().PHP_EOL;
echo "cari nama mirip level settings / vip settings:".PHP_EOL;
foreach (DB::table("admin_permissions")->where("name","like","%level settings%")->orWhere("name","like","%VIP Settings%")->orderBy("name")->get() as $r) {
  echo "  ".$r->slug." | ".$r->name." | ".$r->http_path.PHP_EOL;
}
echo "grup menu yang punya anak ber-uri vip-:".PHP_EOL;
foreach (DB::table("admin_menu")->where("uri","like","vip%")->get() as $m) {
  $p = DB::table("admin_menu")->where("id",$m->parent_id)->first();
  echo "  ".$m->uri." induk=".($p->title ?? "?")." (".$m->parent_id.")".PHP_EOL;
}
P
php /tmp/pw2.php 2>&1 | cut -c1-170 | tail -20'
echo "DIAG_SELESAI"

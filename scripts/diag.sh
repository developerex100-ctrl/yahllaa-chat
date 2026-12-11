#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pf.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "VIP Wares level 1 (identity):".PHP_EOL;
foreach (DB::table("f_vip__wares")->where("level",1)->orderBy("section")->orderBy("item")->get() as $w) {
  echo "  ".$w->section."/".$w->item." file=".($w->file ? basename($w->file) : "-")." value=".($w->value ?: "-")." ware=".($w->ware_id ?? "-").PHP_EOL;
}
echo "badge yang dipegang user 1:".PHP_EOL;
foreach (DB::table("badge_users as bu")->leftJoin("badges as b","b.id","=","bu.badge_id")->where("bu.user_id",1)->get(["bu.badge_id","b.name","bu.is_used","bu.expire"]) as $r) {
  echo "  badge ".$r->badge_id." ".$r->name." used=".$r->is_used." expire=".($r->expire ?: "-").PHP_EOL;
}
P
php /tmp/pf.php 2>&1 | cut -c1-160 | tail -20'
echo "DIAG_SELESAI"

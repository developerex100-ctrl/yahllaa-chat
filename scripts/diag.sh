#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pg.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$t = "f_vip__wares";
echo "kolom: ".implode(",", Schema::getColumnListing($t)).PHP_EOL;
foreach (DB::table($t)->where("level",1)->get() as $w) { echo "  ".json_encode($w).PHP_EOL; }
echo "badge user 1:".PHP_EOL;
foreach (DB::table("badge_users as bu")->leftJoin("badges as b","b.id","=","bu.badge_id")->where("bu.user_id",1)->get() as $r) { echo "  ".json_encode($r).PHP_EOL; }
P
php /tmp/pg.php 2>&1 | cut -c1-200 | tail -16'
echo "DIAG_SELESAI"

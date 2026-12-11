#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/rn.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$u = 1;
$row = DB::table("f_vip__bag")->where("user_id",$u)->where("level",1)->first();
echo "sebelum: vip berakhir ".$row->expires_at.PHP_EOL;
foreach (DB::table("packs")->where("vip_user_id",$row->id)->get() as $p) { echo "  pack target=".$p->target_id." expire=".date("Y-m-d H:i", $p->expire).PHP_EOL; }
Modules\Vip\Services\VipService::grant($u, 1, 30, "buy");
$row2 = DB::table("f_vip__bag")->where("user_id",$u)->where("level",1)->first();
echo "sesudah: vip berakhir ".$row2->expires_at.PHP_EOL;
foreach (DB::table("packs")->where("vip_user_id",$row2->id)->get() as $p) { echo "  pack target=".$p->target_id." expire=".date("Y-m-d H:i", $p->expire).PHP_EOL; }
P
php /tmp/rn.php 2>&1 | cut -c1-160 | tail -8'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qc.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
// Manager = frame VIP 1 lagi, supaya keluar dari daftar jual Store dan tinggal di VIP Center
DB::table("wares")->where("id", 2)->update(["is_active_for_vip" => 1, "level" => 1]);
$w = DB::table("wares")->where("id", 2)->first();
echo "HASIL Manager: vip=".var_export($w->is_active_for_vip,true)." level=".$w->level.PHP_EOL;
$sale = app(Modules\Mall\Services\MallService::class)->getWares(1, (int) $w->type);
echo "  daftar jual type ".$w->type.": ".$sale->count()." item | Manager ikut: ".($sale->contains("id",2) ? "ya" : "tidak").PHP_EOL;
$other = DB::table("wares")->where("type",4)->where("is_active_for_vip",0)->where("enable",1)->where("level",">",0)->first();
if ($other) { echo "  cek label: ".$other->name." level=".$other->level." tampil vip_level=".(app(Modules\Mall\Services\MallService::class)->getWares(1,4)->firstWhere("id",$other->id)->level ?? "-").PHP_EOL; }
P
php /tmp/qc.php 2>&1 | cut -c1-150 | head -6'
echo "DIAG_SELESAI"

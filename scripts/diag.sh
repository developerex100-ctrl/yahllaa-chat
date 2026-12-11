#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qb.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$w = DB::table("wares")->where("name","like","%Manager%")->first();
echo "HASIL Manager: id=".$w->id." vip=".var_export($w->is_active_for_vip,true)." level=".$w->level.PHP_EOL;
$sale = app(Modules\Mall\Services\MallService::class)->getWares(1, (int) $w->type);
echo "  daftar jual type ".$w->type.": ".$sale->count()." item | Manager ikut: ".($sale->contains("id",$w->id) ? "ya" : "tidak").PHP_EOL;
$lv = $sale->map(fn ($x) => $x->name.":".$x->level)->take(4)->implode(" | ");
echo "  contoh level di kartu: ".$lv.PHP_EOL;
P
php /tmp/qb.php 2>&1 | cut -c1-150 | head -6'
echo "DIAG_SELESAI"

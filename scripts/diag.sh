#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qa.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$w = DB::table("wares")->where("name","like","%Manager%")->first();
if (! $w) { echo "HASIL ware Manager tidak ada".PHP_EOL; exit; }
echo "HASIL ware id=".$w->id." type=".$w->type." get_type=".$w->get_type." level=".$w->level." vip=".var_export($w->is_active_for_vip,true)." enable=".$w->enable.PHP_EOL;
echo "  hook listing terdaftar untuk kind: ".implode(",", array_keys(Modules\Mall\Services\StoreKindHooks::all("listing"))).PHP_EOL;
$sale = app(Modules\Mall\Services\MallService::class)->getWares(1, (int) $w->type);
echo "  daftar jual type ".$w->type.": ".$sale->count()." item | Manager ikut: ".($sale->contains("id", $w->id) ? "ya" : "tidak").PHP_EOL;
P
php /tmp/qa.php 2>&1 | cut -c1-150 | head -8; php artisan module:list 2>/dev/null | grep -iE "^\s*\[.*\] (Vip|Wallet)" | cut -c1-90'
echo "DIAG_SELESAI"

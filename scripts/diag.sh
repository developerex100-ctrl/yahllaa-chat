#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qj.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Modules\Vip\Models\VipWare;
$w = VipWare::where("level",7)->where("item","chat_color")->first();
$w->color_1 = "#ff0000"; $w->color_2 = "#00ffd5"; $w->color_3 = "#002cff";
$w->value = "#ff0000,#00ffd5,#002cff";
try { $w->save(); echo "HASIL simpan dengan color_1..3: OK, value=".$w->fresh()->value.PHP_EOL; }
catch (Throwable $e) { echo "HASIL simpan GAGAL: ".substr($e->getMessage(),0,160).PHP_EOL; }
P
php /tmp/qj.php 2>&1 | cut -c1-200 | head -4'
echo "DIAG_SELESAI"

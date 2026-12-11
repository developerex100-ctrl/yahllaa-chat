#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/st4.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$svc = app(Modules\Mall\Services\MallService::class);
foreach ([4,5,6] as $t) {
  $rows = $svc->getWares(1, $t);
  $ids = collect($rows)->pluck("id")->all();
  echo "Store tipe $t: ".count($ids)." item | #2 ".(in_array(2,$ids)?"MASIH TAMPIL":"tersembunyi").PHP_EOL;
}
echo "packs user 1 target #2: ".DB::table("packs")->where("user_id",1)->where("target_id",2)->count().PHP_EOL;
echo "badge VIP 1 dipegang user 1: ".DB::table("badge_users")->where("user_id",1)->where("badge_id",4)->count().PHP_EOL;
P
php /tmp/st4.php 2>&1 | cut -c1-200 | tail -6'
echo "DIAG_SELESAI"

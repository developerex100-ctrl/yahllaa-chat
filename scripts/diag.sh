#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/st.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$cat = app(Modules\Mall\Contracts\WareCatalog::class);
echo "item bertaut VIP: ".json_encode(DB::table("wares")->where("is_active_for_vip",1)->whereIn("type",[4,5,6])->get(["id","type","level","title"])->all()).PHP_EOL;
foreach ([4,5,6] as $t) { $ids = $cat->onSale($t)->pluck("id")->all(); echo "Store tipe $t tampil: ".count($ids)." item, #2 ".(in_array(2,$ids)?"MASIH TAMPIL":"tersembunyi").PHP_EOL; }
echo "#2 bisa dibeli di Store: ".($cat->forSale(2) ? "ya" : "tidak").PHP_EOL;
echo "#2 tetap ada di bag user 1: ".DB::table("packs")->where("user_id",1)->where("target_id",2)->count().PHP_EOL;
P
php /tmp/st.php 2>&1 | cut -c1-220 | tail -10'
echo "DIAG_SELESAI"

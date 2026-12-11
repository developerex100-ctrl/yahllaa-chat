#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "file di server (jumlah filter is_active_for_vip):"
docker exec "$C" sh -c 'grep -c "is_active_for_vip" /app/Modules/Mall/Services/EloquentWareCatalog.php 2>/dev/null || echo 0'
docker exec "$C" sh -c 'cat > /tmp/st2.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$cat = app(Modules\Mall\Contracts\WareCatalog::class);
$q = $cat->onSale(4);
echo "kelas: ".get_class($cat).PHP_EOL;
echo "sql: ".$q->toSql().PHP_EOL;
echo "id tampil: ".json_encode($q->pluck("id")->all()).PHP_EOL;
echo "baris #2: ".json_encode(DB::table("wares")->where("id",2)->get(["id","is_active_for_vip","get_type","enable"])->all()).PHP_EOL;
P
php /tmp/st2.php 2>&1 | cut -c1-300 | tail -6'
echo "DIAG_SELESAI"

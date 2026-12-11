#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vb2.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$before = Modules\Vip\Models\VipBagItem::where("user_id",$u->id)->count();
try { Modules\Vip\Services\VipService::purchase($u, 1); echo "BELI VIP 1: OK".PHP_EOL; }
catch (Throwable $e) { echo "BELI VIP 1: ".get_class($e)." | ".$e->getMessage().PHP_EOL; }
echo "isi tas VIP sebelum ".$before." sesudah ".Modules\Vip\Models\VipBagItem::where("user_id",$u->id)->count().PHP_EOL;
P
php /tmp/vb2.php 2>&1 | tail -6'
echo "DIAG_SELESAI"

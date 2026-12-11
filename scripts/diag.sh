#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vb.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
echo "user ".$u->id." saldo koin: ".($u->coins ?? $u->balance ?? "?").PHP_EOL;
$lv = Modules\Vip\Models\VipLevel::where("level",1)->first();
echo "VIP1 harga ".$lv->price_coins." hari ".$lv->days." can_buy ".(int)$lv->can_buy." is_open ".(int)$lv->is_open.PHP_EOL;
echo "wallet.charge_coins terdaftar: ".(App\Support\FeatureCalls::has("wallet.charge_coins")?"ya":"TIDAK").PHP_EOL;
echo "wallet.credit_coins terdaftar: ".(App\Support\FeatureCalls::has("wallet.credit_coins")?"ya":"TIDAK").PHP_EOL;
try { Modules\Vip\Services\VipService::purchase($u, 1); echo "BELI OK".PHP_EOL; }
catch (Throwable $e) { echo "GAGAL: ".get_class($e)." | ".$e->getMessage().PHP_EOL." di ".basename($e->getFile()).":".$e->getLine().PHP_EOL; }
P
php /tmp/vb.php 2>&1 | tail -12'
echo "DIAG_SELESAI"

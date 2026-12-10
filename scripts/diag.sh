#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'php artisan migrate:status 2>/dev/null | grep -E "let_vip_level|vip_wares"'
docker exec "$C" sh -c 'cat > /tmp/w8.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Modules\VipCenter\Entities\VipLevel;
foreach (["null"=>null,"kosong"=>""] as $label=>$val) {
  try {
    DB::beginTransaction();
    VipLevel::query()->create(["number"=>99,"name"=>"uji","image"=>$val,"background"=>$val,"price"=>0,"days"=>30,"pin_chats"=>0,"privileges"=>json_encode([]),"enabled"=>1]);
    echo "simpan gambar $label: BERHASIL".PHP_EOL;
  } catch (Throwable $e) { echo "simpan gambar $label: GAGAL -> ".substr($e->getMessage(),0,160).PHP_EOL; }
  DB::rollBack();
}
$c = new Modules\VipCenter\Http\Controllers\Admin\VipLevelController();
$m = new ReflectionMethod($c, "form"); $m->setAccessible(true);
try { $f = $m->invoke($c); echo "form dibangun: OK (".get_class($f).")".PHP_EOL; } catch (Throwable $e) { echo "form: GAGAL ".substr($e->getMessage(),0,160).PHP_EOL; }
P
php /tmp/w8.php 2>&1 | tail -5'
echo "DIAG_SELESAI"

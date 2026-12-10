#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/w7.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Modules\VipCenter\Entities\VipLevel;
echo "uji 1: simpan dengan gambar kosong (null) seperti form".PHP_EOL;
try {
  DB::beginTransaction();
  VipLevel::query()->create(["number"=>99,"name"=>"uji","image"=>null,"background"=>null,"price"=>0,"days"=>30,"pin_chats"=>0,"privileges"=>json_encode([]),"enabled"=>1]);
  echo "  hasil: BERHASIL".PHP_EOL;
} catch (Throwable $e) { echo "  hasil: GAGAL -> ".substr($e->getMessage(),0,230).PHP_EOL; }
DB::rollBack();
echo "uji 2: simpan dengan gambar string kosong".PHP_EOL;
try {
  DB::beginTransaction();
  VipLevel::query()->create(["number"=>99,"name"=>"uji","image"=>"","background"=>"","price"=>0,"days"=>30,"pin_chats"=>0,"privileges"=>json_encode([]),"enabled"=>1]);
  echo "  hasil: BERHASIL".PHP_EOL;
} catch (Throwable $e) { echo "  hasil: GAGAL -> ".substr($e->getMessage(),0,230).PHP_EOL; }
DB::rollBack();
echo "=== error terakhir di log ===".PHP_EOL;
P
php /tmp/w7.php 2>&1 | tail -8'
docker exec "$C" sh -c 'grep -E "vip_levels|VipLevel|VipCenter" storage/logs/laravel.log 2>/dev/null | tail -3 | cut -c1-300'
echo "DIAG_SELESAI"

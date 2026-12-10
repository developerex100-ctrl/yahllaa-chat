#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wa.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Modules\VipCenter\Entities\VipLevel;
$shapes = ["daftar nilai" => ["vip_icon","entrance"], "centang 0/1" => ["vip_icon"=>1,"entrance"=>0,"chat_bubble"=>"1"]];
foreach ($shapes as $label => $value) {
  DB::beginTransaction();
  try {
    $row = VipLevel::query()->create(["number"=>77,"name"=>"uji","image"=>null,"background"=>null,"price"=>100,"days"=>30,"pin_chats"=>0,"privileges"=>$value,"enabled"=>1]);
    $fresh = DB::table("vip_levels")->where("id",$row->id)->first();
    echo "bentuk ".$label.": BERHASIL, privileges tersimpan = ".var_export($fresh->privileges,true).PHP_EOL;
  } catch (Throwable $e) {
    echo "bentuk ".$label.": GAGAL -> ".substr($e->getMessage(),0,150).PHP_EOL;
  }
  DB::rollBack();
}
echo "jumlah level sekarang: ".DB::table("vip_levels")->count().PHP_EOL;
P
php /tmp/wa.php 2>&1 | tail -5'
echo "DIAG_SELESAI"

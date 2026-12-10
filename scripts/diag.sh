#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wb.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$app->instance("env", "testing");
$adminId = (int) DB::table("admin_users")->orderBy("id")->value("id");
Auth::guard(config("admin.auth.guard"))->loginUsingId($adminId);
DB::table("vip_levels")->where("number", 77)->delete();
$payload = ["number"=>"77","name"=>"Uji panel","price"=>"100","days"=>"30","pin_chats"=>"0",
  "privileges"=>["vip_icon","entrance"],"enabled"=>"1",
  "color_page"=>"#111111","color_gold"=>"#FFD700","color_light"=>"#FFF3B0"];
$req = Illuminate\Http\Request::create("/admin/vip-levels", "POST", $payload);
$app->instance("request", $req);
Illuminate\Support\Facades\Facade::clearResolvedInstance("request");
try {
  $c = new Modules\VipCenter\Http\Controllers\Admin\VipLevelController();
  $res = $c->store();
  echo "store() selesai, respons ".get_class($res).PHP_EOL;
} catch (Throwable $e) {
  echo "store() GAGAL: ".substr($e->getMessage(), 0, 200).PHP_EOL;
}
$row = DB::table("vip_levels")->where("number", 77)->first();
if ($row === null) { echo "baris tidak tersimpan".PHP_EOL; }
else { echo "TERSIMPAN: ".$row->name." | privileges=".var_export($row->privileges,true)." | image=".var_export($row->image,true)." | price=".$row->price.PHP_EOL; }
DB::table("vip_levels")->where("number", 77)->delete();
P
php /tmp/wb.php 2>&1 | tail -5'
echo "DIAG_SELESAI"

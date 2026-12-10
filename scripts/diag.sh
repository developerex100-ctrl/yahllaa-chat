#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/w9.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$app->instance("env", "testing");
$adminId = (int) DB::table("admin_users")->orderBy("id")->value("id");
Auth::guard(config("admin.auth.guard"))->loginUsingId($adminId);
DB::table("vip_levels")->where("number", 77)->delete();
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/admin/vip-levels", "POST", [
  "number" => 77, "name" => "Uji panel", "price" => 100, "days" => 30, "pin_chats" => 0,
  "privileges" => ["vip_icon", "entrance"],
  "enabled" => 1, "color_page" => "#111111", "color_gold" => "#FFD700", "color_light" => "#FFF3B0",
]);
$req->headers->set("referer", "http://127.0.0.1/admin/vip-levels");
try {
  $res = $kernel->handle($req);
  echo "POST /admin/vip-levels -> HTTP ".$res->getStatusCode().PHP_EOL;
} catch (Throwable $e) {
  echo "POST GAGAL: ".substr($e->getMessage(), 0, 200).PHP_EOL;
}
$row = DB::table("vip_levels")->where("number", 77)->first();
if ($row === null) { echo "baris tidak tersimpan".PHP_EOL; }
else { echo "tersimpan: name=".$row->name." privileges=".var_export($row->privileges, true)." image=".var_export($row->image, true).PHP_EOL; }
DB::table("vip_levels")->where("number", 77)->delete();
echo "baris uji dibersihkan".PHP_EOL;
P
php /tmp/w9.php 2>&1 | tail -6'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/akhir.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$app->instance("request", Illuminate\Http\Request::create("/admin/vip-levels", "GET"));
Auth::guard(config("admin.auth.guard"))->loginUsingId(DB::table("admin_users")->orderBy("id")->value("id"));
foreach ([["grid VIP Levels", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "grid"], ["form VIP Levels", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "form"], ["grid VIP Dedicate", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "grid"], ["form VIP Dedicate", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "form"]] as [$l,$c,$m]) {
    try { $o=new $c(); $r=new ReflectionMethod($o,$m); $r->setAccessible(true); $h=(string)$r->invoke($o)->render(); echo $l.": OK ".strlen($h)." karakter".PHP_EOL; }
    catch (Throwable $e) { echo $l.": GAGAL ".substr($e->getMessage(),0,160).PHP_EOL; }
}
try { new Modules\VoiceRooms\Domain\Repositories\RoomEarningsRepository(); echo "repo gaji room: OK".PHP_EOL; }
catch (Throwable $e) { echo "repo gaji room: GAGAL ".substr($e->getMessage(),0,160).PHP_EOL; }
try { $r = new Modules\VoiceRooms\Domain\Repositories\RoomEarningsRepository(); $x = $r->searchRoomSalary(1); echo "baca gaji room: OK (".($x?"ada baris":"kosong").")".PHP_EOL; }
catch (Throwable $e) { echo "baca gaji room: GAGAL ".substr($e->getMessage(),0,160).PHP_EOL; }
echo "level VIP tersimpan: ".Modules\VipCenter\Entities\VipLevel::count().PHP_EOL;
P
php /tmp/akhir.php 2>&1 | tail -12'
echo "DIAG_SELESAI"

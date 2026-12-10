#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/final.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$app->instance("request", Illuminate\Http\Request::create("/admin/vip-levels", "GET"));
Auth::guard(config("admin.auth.guard"))->loginUsingId(DB::table("admin_users")->orderBy("id")->value("id"));
foreach ([["grid VIP Levels", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "grid"], ["form VIP Levels", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "form"], ["grid VIP Dedicate", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "grid"], ["form VIP Dedicate", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "form"]] as [$l,$c,$m]) {
    try { $o=new $c(); $r=new ReflectionMethod($o,$m); $r->setAccessible(true); $h=(string)$r->invoke($o)->render(); echo $l.": OK ".strlen($h)." karakter".PHP_EOL; }
    catch (Throwable $e) { echo $l.": GAGAL ".substr($e->getMessage(),0,180).PHP_EOL; }
}
try { $repo = new Modules\VoiceRooms\Domain\Repositories\RoomEarningsRepository(); echo "repo gaji room: OK".PHP_EOL; }
catch (Throwable $e) { echo "repo gaji room: GAGAL ".substr($e->getMessage(),0,180).PHP_EOL; }
try { echo "model RoomTargetEarning: ".(class_exists("Modules\\VoiceRooms\\Entities\\RoomTargetEarning")?"ada":"hilang")." tabel=".(Schema::hasTable("room_target_earnings")?"ada":"tidak").PHP_EOL; }
catch (Throwable $e) { echo "cek model: GAGAL".PHP_EOL; }
P
php /tmp/final.php 2>&1 | tail -12'
echo "=== galat hari ini sejak deploy 14:28 ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%F).log; awk -v t="2026-12-10 14:28" "/^\[2026/ { if (\$0 > \"[\"t) print }" "$f" 2>/dev/null | grep -E "ERROR" | tail -5 | cut -c1-200; echo "(selesai)"'
echo "DIAG_SELESAI"

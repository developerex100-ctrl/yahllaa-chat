#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vipgrid.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$app->instance("request", Illuminate\Http\Request::create("/admin/vip-levels", "GET"));
Auth::guard(config("admin.auth.guard"))->loginUsingId(DB::table("admin_users")->orderBy("id")->value("id"));
foreach ([["grid Levels", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "grid"], ["form Levels", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "form"], ["grid Dedicate", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "grid"], ["form Dedicate", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "form"]] as [$label, $cls, $m]) {
    try {
        $c = new $cls();
        $r = new ReflectionMethod($c, $m); $r->setAccessible(true);
        $obj = $r->invoke($c);
        $html = (string) $obj->render();
        echo $label.": OK ".strlen($html)." karakter".PHP_EOL;
    } catch (Throwable $e) {
        echo $label.": GAGAL ".get_class($e).": ".substr($e->getMessage(),0,240)." @ ".basename($e->getFile()).":".$e->getLine().PHP_EOL;
    }
}
P
php /tmp/vipgrid.php 2>&1 | tail -20'
echo "DIAG_SELESAI"

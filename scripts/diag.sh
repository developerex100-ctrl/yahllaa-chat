#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'ls Modules/VipCenter/Http/Controllers/Admin/ Modules/VipCenter/Resources/views 2>&1; php artisan migrate:status 2>/dev/null | grep -i vip_wares || echo "migrasi vip_wares belum tercatat"'
docker exec "$C" sh -c 'cat > /tmp/w.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$app->instance("request", Illuminate\Http\Request::create("/admin/vip-wares", "GET"));
Auth::guard(config("admin.auth.guard"))->loginUsingId(DB::table("admin_users")->orderBy("id")->value("id"));
echo "tabel vip_wares: ".(Schema::hasTable("vip_wares")?"ada":"tidak").PHP_EOL;
echo "menu VIP Wares: ".(DB::table("admin_menu")->where("uri","vip-wares")->exists()?"ada":"tidak").PHP_EOL;
view()->share("errors", new Illuminate\Support\ViewErrorBag());
try { $c=new Modules\VipCenter\Http\Controllers\Admin\VipWareController(); $h=(string)$c->index(new Encore\Admin\Layout\Content())->render(); echo "layar VIP Wares: OK ".strlen($h)." karakter".PHP_EOL; }
catch (Throwable $e) { echo "layar VIP Wares: GAGAL ".substr($e->getMessage(),0,200).PHP_EOL; }
P
php /tmp/w.php 2>&1 | tail -6'
echo "DIAG_SELESAI"

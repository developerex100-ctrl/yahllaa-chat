#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'grep -c "seller.browse" /app/Modules/Wallet/feature.json; cat > /tmp/po.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$o = App\Admin\Support\BasePermissions::owners();
echo "pemilik seller.browse: ".json_encode($o["seller.browse"] ?? null).PHP_EOL;
echo "modul Wallet aktif: ".(Nwidart\Modules\Facades\Module::has("Wallet") && Nwidart\Modules\Facades\Module::isEnabled("Wallet") ? "ya" : "tidak").PHP_EOL;
$rows = Illuminate\Support\Facades\DB::table("admin_permissions")->where("slug","like","seller.%")->get();
echo "ditawarkan: ".App\Admin\Support\BasePermissions::offered($rows)->count().PHP_EOL;
P
php /tmp/po.php 2>&1 | cut -c1-160 | head -8'
echo "DIAG_SELESAI"

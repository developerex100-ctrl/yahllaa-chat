#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'grep -n "seller.browse" /app/database/seeders/PermissionTypeSeeder.php | head -2; cat > /tmp/pr.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$b = Database\Seeders\PermissionTypeSeeder::baseSlugs();
echo "base seller.browse: ".(isset($b["seller.browse"]) ? "ya" : "tidak").PHP_EOL;
$ret = App\Support\FeatureRegistrations::retiredPermissionSlugs();
echo "retired seller: ".(in_array("seller.browse", $ret, true) ? "ya" : "tidak").PHP_EOL;
$rows = Illuminate\Support\Facades\DB::table("admin_permissions")->where("slug","like","seller.%")->get();
echo "ditawarkan: ".App\Admin\Support\BasePermissions::offered($rows)->count().PHP_EOL;
P
php /tmp/pr.php 2>&1 | cut -c1-160 | head -8'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pi.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$rows = DB::table("admin_permissions")->where("category","Vip")->get();
$offered = App\Admin\Support\BasePermissions::offered($rows);
echo "izin kategori Vip: ".count($rows)." | ditawarkan ke form role: ".$offered->count().PHP_EOL;
$g = App\Support\PermissionGroups::byCategory($offered);
foreach ($g as $cat => $groups) { echo "  tab [".$cat."]: ".implode(", ", array_keys($groups)).PHP_EOL; }
P
php /tmp/pi.php 2>&1 | cut -c1-170 | head -12'
echo "DIAG_SELESAI"

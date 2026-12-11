#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pl.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$rows = DB::table("admin_permissions")->where("category","Vip")->get();
echo "VIP: ".count($rows)." izin kat Vip, ditawarkan ".App\Admin\Support\BasePermissions::offered($rows)->count().PHP_EOL;
foreach (App\Support\PermissionGroups::byCategory(App\Admin\Support\BasePermissions::offered($rows)) as $cat => $g) { echo "  tab [".$cat."]: ".implode(", ", $g->keys()->all()).PHP_EOL; }
echo "menu panel seller:".PHP_EOL;
foreach (DB::table("admin_menu")->where("uri","like","%sell%")->get() as $m) {
  $p = DB::table("admin_menu")->where("id",$m->parent_id)->first();
  echo "  uri=".$m->uri." judul=".$m->title." izin=".($m->permission ?? "-")." induk=".($p->title ?? "?")." id=".$m->id.PHP_EOL;
}
P
php /tmp/pl.php 2>&1 | cut -c1-175 | head -14'
echo "DIAG_SELESAI"

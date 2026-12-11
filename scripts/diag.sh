#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pv.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$rows = DB::table("admin_permissions")->where("slug","like","%vip%")->orderBy("slug")->get();
echo "izin ber-slug vip: ".count($rows).PHP_EOL;
foreach ($rows as $r) { echo "  ".$r->slug." | ".$r->name." | ".$r->http_method." ".$r->http_path.PHP_EOL; }
echo "menu VIP:".PHP_EOL;
$sec = DB::table("admin_menu")->where("parent_id",0)->where("title","VIP")->first();
if ($sec) { echo "  section id=".$sec->id.PHP_EOL;
  foreach (DB::table("admin_menu")->where("parent_id",$sec->id)->orderBy("order")->get() as $m) { echo "   - ".$m->uri." | ".$m->title." | izin: ".$m->permission.PHP_EOL; } }
else { echo "  tidak ada section VIP".PHP_EOL; }
P
php /tmp/pv.php 2>&1 | cut -c1-170 | tail -32'
echo "DIAG_SELESAI"

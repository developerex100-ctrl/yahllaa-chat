#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pw3.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "section atas yang judulnya mengandung VIP:".PHP_EOL;
foreach (DB::table("admin_menu")->where("parent_id",0)->where("title","like","%VIP%")->orderBy("id")->get() as $s) {
  echo "  id=".$s->id." judul=".$s->title." uri=".($s->uri ?? "-").PHP_EOL;
  foreach (DB::table("admin_menu")->where("parent_id",$s->id)->orderBy("order")->get() as $m) {
    echo "     - ".($m->uri ?? "-")." | ".$m->title." | izin: ".($m->permission ?? "-").PHP_EOL;
  }
}
P
php /tmp/pw3.php 2>&1 | cut -c1-160 | tail -24'
echo "DIAG_SELESAI"

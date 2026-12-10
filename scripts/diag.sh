#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/w3.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
foreach (DB::table("wares")->where("type",6)->where("enable",1)->orderByDesc("id")->get() as $w) {
  $a = (array) $w;
  $files = [];
  foreach ($a as $k=>$v) { if (is_string($v) && $v !== "" && preg_match("/\.(svga|pag|vap|mp4|webp|png|gif|jpg)$/i", $v)) { $files[] = $k."=".$v; } }
  echo "#".$w->id." ".($w->name ?: $w->title)." -> ".($files ? implode(" | ", $files) : "TIDAK ADA BERKAS ANIMASI").PHP_EOL;
}
P
php /tmp/w3.php 2>&1 | tail -8'
echo "DIAG_SELESAI"

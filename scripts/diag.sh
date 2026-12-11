#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pz.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$u = []; foreach (DB::table("admin_menu")->whereNotNull("uri")->where("uri","<>","")->get() as $m) { $x = ltrim((string)$m->uri,"/"); if (preg_match("#^https?://#",$x)||$x==="#") continue; $u[str_starts_with($x,"admin")?$x:"admin/".$x] = $m->title; }
$bad = []; $n = 0;
foreach ($u as $path => $title) {
  $c = curl_init("http://127.0.0.1:8000/".$path); curl_setopt_array($c, [CURLOPT_RETURNTRANSFER=>1, CURLOPT_NOBODY=>1, CURLOPT_TIMEOUT=>15]); curl_exec($c); $code = curl_getinfo($c, CURLINFO_HTTP_CODE); curl_close($c); $n++;
  if ($code === 404 || $code >= 500 || $code === 0) $bad[] = $code." ".$title." /".$path;
}
echo "HASIL dicek ".$n." halaman, bermasalah ".count($bad).PHP_EOL;
foreach ($bad as $b) echo "  ".$b.PHP_EOL;
P
php /tmp/pz.php 2>&1 | cut -c1-120 | head -50'
echo "DIAG_SELESAI"

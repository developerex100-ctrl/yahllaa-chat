#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/bd.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
echo "== app_features ==".PHP_EOL;
foreach (Illuminate\Support\Facades\DB::table("app_features")->get() as $r) { echo json_encode($r, JSON_UNESCAPED_UNICODE).PHP_EOL; }
echo "== folder modul ==".PHP_EOL;
foreach (glob("/app/Modules/*", GLOB_ONLYDIR) as $d) { echo basename($d)." ".(file_exists($d."/feature.json")?"feature.json":"-").PHP_EOL; }
echo "== rute badges ==".PHP_EOL;
$n=0; foreach (app("router")->getRoutes() as $r) { if (str_contains($r->uri(),"badges")) { $n++; if ($n<=4) echo $r->uri().PHP_EOL; } } echo "total rute badges: ".$n.PHP_EOL;
echo "== tabel badge ==".PHP_EOL;
foreach (Illuminate\Support\Facades\DB::select("show tables") as $t) { $v=array_values((array)$t)[0]; if (str_contains($v,"badge")||str_contains($v,"lencana")) { echo $v." rows=".Illuminate\Support\Facades\DB::table($v)->count().PHP_EOL; } }
P
php /tmp/bd.php 2>&1 | cut -c1-230 | tail -40'
echo "DIAG_SELESAI"

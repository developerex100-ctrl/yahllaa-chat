#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/py.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$routes = []; foreach (app("router")->getRoutes() as $r) { if (in_array("GET", $r->methods()) && ! str_contains($r->uri(), "{")) $routes[$r->uri()] = true; }
$bad = [];
foreach (DB::table("admin_menu")->whereNotNull("uri")->where("uri","<>","")->get() as $m) {
  $u = ltrim((string) $m->uri, "/");
  if (preg_match("#^https?://#", $u) || $u === "#") continue;
  $full = str_starts_with($u, "admin") ? $u : "admin/".$u;
  if (! isset($routes[$full]) && ! isset($routes[$u])) $bad[] = $m->title." => ".$full;
}
echo "HASIL menu tanpa rute: ".count($bad).PHP_EOL;
foreach (array_slice($bad, 0, 40) as $b) echo "  ".$b.PHP_EOL;
P
php /tmp/py.php 2>&1 | cut -c1-120 | head -46'
echo "DIAG_SELESAI"

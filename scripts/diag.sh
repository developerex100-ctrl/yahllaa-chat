#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wg.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$cols = Schema::getColumnListing("app_features");
echo "kolom app_features: ".implode(",", array_slice($cols, 0, 10)).PHP_EOL;
foreach (DB::table("app_features")->orderBy("id")->get() as $r) {
  $slug = $r->slug ?? ($r->key ?? "?");
  $on = $r->status ?? ($r->enabled ?? ($r->is_open ?? "?"));
  echo "  ".$slug." = ".var_export($on, true).PHP_EOL;
}
P
php /tmp/wg.php 2>&1 | tail -30'
echo "DIAG_SELESAI"

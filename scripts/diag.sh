#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pe.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "kolom role_categories: ".implode(",", Schema::getColumnListing("role_categories")).PHP_EOL;
foreach (DB::table("role_categories")->get() as $r) { echo "  ".json_encode($r).PHP_EOL; }
echo "enum category: ".json_encode(DB::selectOne("SHOW COLUMNS FROM admin_permissions LIKE \"category\"")->Type ?? "-").PHP_EOL;
P
php /tmp/pe.php 2>&1 | cut -c1-230 | tail -12'
echo "DIAG_SELESAI"

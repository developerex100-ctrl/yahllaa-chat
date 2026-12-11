#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/px.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
echo "HASIL seller di feature.json server: ".substr_count(file_get_contents("/app/Modules/Wallet/feature.json"), "seller.browse").PHP_EOL;
P
php /tmp/px.php 2>&1 | head -3; grep -c "seller" /app/Modules/Wallet/feature.json'
echo "DIAG_SELESAI"

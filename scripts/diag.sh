#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pt.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$all = DB::table("admin_permissions")->get();
echo "HASIL total izin: ".count($all)." | ditawarkan ".App\Admin\Support\BasePermissions::offered($all)->count().PHP_EOL;
$byCat = $all->groupBy("category")->map->count()->sortDesc()->take(8);
foreach ($byCat as $c => $n) { echo "  kat [".$c."]: ".$n.PHP_EOL; }
P
php /tmp/pt.php 2>&1 | cut -c1-150 | head -12; echo "--- salinan berkas lain ---"; find /app /opt /srv /var/www /root -maxdepth 6 -name "BasePermissions.php" 2>/dev/null | head -6'
echo "DIAG_SELESAI"

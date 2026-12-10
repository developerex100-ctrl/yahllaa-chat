#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vipcheck.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();
echo "terjemahan: ".__("vipcenter::feature.levels").PHP_EOL;
try {
    echo "withCount holders: ".Modules\VipCenter\Entities\VipLevel::withCount("holders")->count()." baris".PHP_EOL;
} catch (Throwable $e) { echo "GAGAL withCount: ".get_class($e).": ".$e->getMessage().PHP_EOL; }
try {
    $c = new Modules\VipCenter\Http\Controllers\Admin\VipLevelController();
    $html = (string) $c->index(new Encore\Admin\Layout\Content());
    echo "grid VIP Levels: OK, ".strlen($html)." karakter".PHP_EOL;
} catch (Throwable $e) { echo "GAGAL grid: ".get_class($e).": ".$e->getMessage()." @ ".basename($e->getFile()).":".$e->getLine().PHP_EOL; }
try {
    $d = new Modules\VipCenter\Http\Controllers\Admin\VipDedicateController();
    $html = (string) $d->index(new Encore\Admin\Layout\Content());
    echo "grid VIP Dedicate: OK, ".strlen($html)." karakter".PHP_EOL;
} catch (Throwable $e) { echo "GAGAL dedicate: ".get_class($e).": ".$e->getMessage()." @ ".basename($e->getFile()).":".$e->getLine().PHP_EOL; }
P
php /tmp/vipcheck.php 2>&1 | tail -8'
echo "=== galat terakhir di log ==="
docker logs "$C" --tail 300 2>&1 | grep -iE "VipLevel|VipDedicate|vipcenter|RelationNotFound" | tail -5
echo "DIAG_SELESAI"

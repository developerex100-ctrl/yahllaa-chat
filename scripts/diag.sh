#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "file di server:"; docker exec "$C" sh -c 'grep -c "is_active_for_vip" /app/Modules/Mall/Services/EloquentWareCatalog.php; ls /app/Modules/Mall | grep -i "sig\|module.json"; ls -la /app/Modules/Mall/*.sig /app/Modules/Mall/signature* 2>/dev/null | head -3'
docker exec "$C" sh -c 'cat > /tmp/st2.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$q = app(Modules\Mall\Contracts\WareCatalog::class)->onSale(4);
echo "kelas katalog: ".get_class(app(Modules\Mall\Contracts\WareCatalog::class)).PHP_EOL;
echo "sql: ".$q->toSql().PHP_EOL;
echo "id tampil: ".json_encode($q->pluck("id")->all()).PHP_EOL;
echo "nilai #2: ".json_encode(Illuminate\Support\Facades\DB::table("wares")->where("id",2)->get(["id","is_active_for_vip","get_type","enable"])->all()).PHP_EOL;
P
php /tmp/st2.php 2>&1 | cut -c1-300 | tail -8'
echo "DIAG_SELESAI"

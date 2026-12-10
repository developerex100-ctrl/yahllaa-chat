#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vipcheck.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$g = config("admin.auth.guard");
$admin = Modules\VipCenter\Entities\VipLevel::query()->first();
$aid = DB::table("admin_users")->orderBy("id")->value("id");
Auth::guard($g)->loginUsingId($aid);
echo "masuk sebagai admin id ".$aid." guard ".$g.PHP_EOL;
foreach ([["Levels index", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "index"], ["Levels create", Modules\VipCenter\Http\Controllers\Admin\VipLevelController::class, "create"], ["Dedicate index", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "index"], ["Dedicate create", Modules\VipCenter\Http\Controllers\Admin\VipDedicateController::class, "create"]] as [$label, $cls, $method]) {
    try {
        $c = new $cls();
        $content = new Encore\Admin\Layout\Content();
        $c->$method($content);
        $html = method_exists($content, "render") ? $content->render() : (string) $content;
        echo $label.": OK ".strlen($html)." karakter".PHP_EOL;
    } catch (Throwable $e) {
        echo $label.": GAGAL ".get_class($e).": ".$e->getMessage()." @ ".basename($e->getFile()).":".$e->getLine().PHP_EOL;
    }
}
P
php /tmp/vipcheck.php 2>&1 | tail -10'
echo "DIAG_SELESAI"

#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qe.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$f = DB::table("app_features")->where("slug","lencana")->first();
echo "HASIL lencana: ".( $f ? json_encode(array_filter((array) $f, fn($v) => !is_null($v))) : "tidak ada").PHP_EOL;
foreach (DB::table("badges")->get(["id","name","image","aspect","priority"]) as $b) { echo "  badge #".$b->id." ".$b->name." img=".basename((string)$b->image)." aspect=".$b->aspect.PHP_EOL; }
foreach (DB::table("badge_users")->where("user_id",1)->get() as $u) { echo "  user1 badge #".$u->badge_id." shown=".var_export($u->shown ?? null,true)." expire=".($u->expire_at ?? "-").PHP_EOL; }
echo "  held: ".substr(json_encode(Modules\Badges\Support\Badges::held([1]), JSON_UNESCAPED_SLASHES),0,300).PHP_EOL;
P
php /tmp/qe.php 2>&1 | cut -c1-200 | head -12'
echo "DIAG_SELESAI"

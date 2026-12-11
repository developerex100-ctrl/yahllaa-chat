#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vb.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "saklar medal: ".(Modules\Vip\Support\VipBadges::available() ? "aktif" : "mati").PHP_EOL;
echo "== badge per level ==".PHP_EOL;
foreach (range(1,7) as $lv) {
  $w = DB::table("f_vip__levels")->where("level",$lv)->value("badge_url");
  $r = Modules\Vip\Support\VipBadges::rowForLevel($lv);
  echo "VIP $lv gambar=".($w ? basename($w) : "-")." badge=".($r ? "#".$r->id." ".$r->name." aspect=".$r->aspect." type=".$r->image_type : "-").PHP_EOL;
}
echo "== VIP yang dipegang user 1 ==".PHP_EOL;
foreach (DB::table("f_vip__bag")->where("user_id",1)->get() as $b) { echo "level=".$b->level." expires=".$b->expires_at.PHP_EOL; }
$mine = DB::table("f_vip__bag")->where("user_id",1)->orderByDesc("level")->first();
if ($mine) { Modules\Vip\Support\VipBadges::grant(1,(int)$mine->level,(int)DB::table("f_vip__bag")->where("id",$mine->id)->count()*0+30); }
echo "== badge user 1 ==".PHP_EOL;
foreach (DB::table("badge_users")->where("user_id",1)->get() as $b) { echo "badge=".$b->badge_id." shown=".$b->shown." source=".$b->source." expires=".$b->expires_at.PHP_EOL; }
$held = Modules\Badges\Support\Badges::held([1]);
echo "dibaca app: ".json_encode($held, JSON_UNESCAPED_SLASHES).PHP_EOL;
P
php /tmp/vb.php 2>&1 | cut -c1-230 | tail -30'
echo "DIAG_SELESAI"

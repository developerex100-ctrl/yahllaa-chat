#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/vbag.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "bag Store aktif: ".(Modules\Vip\Support\VipBagItems::available() ? "ya" : "tidak").PHP_EOL;
echo "== item Store per jenis ==".PHP_EOL;
foreach ([4,5,6] as $t) { echo "type $t: ".DB::table("wares")->where("type",$t)->count()." item".PHP_EOL; }
$w = DB::table("wares")->where("type",4)->where("enable",1)->orderBy("id")->first();
if ($w) {
  DB::table("wares")->where("id",$w->id)->update(["level"=>1,"is_active_for_vip"=>1]);
  echo "ditautkan ke VIP 1: #".$w->id." ".($w->title ?: $w->name).PHP_EOL;
}
$before = DB::table("packs")->where("user_id",1)->count();
Modules\Vip\Support\VipBagItems::deliver(1, (int) DB::table("f_vip__bag")->where("user_id",1)->where("level",1)->value("id"), 1, now()->addDays(30), true);
$row = DB::table("f_vip__bag")->where("user_id",1)->where("level",1)->first();
echo "== packs user 1 ==".PHP_EOL;
echo "sebelum=$before sesudah=".DB::table("packs")->where("user_id",1)->count().PHP_EOL;
foreach (DB::table("packs")->where("vip_user_id",$row->id)->get() as $p) {
  echo "pack target=".$p->target_id." type=".$p->type." days=".$p->days." expire=".$p->expire." using=".$p->using.PHP_EOL;
}
echo "== badge ==".PHP_EOL;
echo "badge VIP 1 user 1: ".DB::table("badge_users")->where("user_id",1)->whereIn("badge_id",DB::table("badges")->where("name","VIP 1")->pluck("id"))->count().PHP_EOL;
P
php /tmp/vbag.php 2>&1 | cut -c1-200 | tail -25'
echo "DIAG_SELESAI"

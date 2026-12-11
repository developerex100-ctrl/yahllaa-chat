#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qi.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
// warna nama = privilese 18: hidupkan untuk VIP 1-7 supaya privilegeColor mengembalikan warna level
foreach (DB::table("f_vip__levels")->orderBy("level")->pluck("level") as $level) {
  $row = DB::table("f_vip__privileges")->where("level",$level)->where("kind",18)->first();
  $data = ["name" => "Name colour", "mode" => "switch", "user_switch" => 1, "updated_at" => now()];
  if ($row) { DB::table("f_vip__privileges")->where("id",$row->id)->update($data); }
  else { DB::table("f_vip__privileges")->insert($data + ["level" => $level, "kind" => 18, "created_at" => now()]); }
}
echo "HASIL privilese warna nama (kind 18):".PHP_EOL;
foreach (DB::table("f_vip__privileges")->where("kind",18)->orderBy("level")->get() as $p) { echo "  VIP ".$p->level." mode=".$p->mode.PHP_EOL; }
$tbl = DB::getSchemaBuilder()->hasTable("user_vips") ? "user_vips" : "f_vip__user_vips";
$u = DB::table($tbl)->where("expires_at",">",now())->orderByDesc("level")->first();
if ($u) {
  $user = App\Models\User::find($u->user_id);
  echo "  uji user ".$u->user_id." VIP ".$u->level." -> warna: ".Modules\Vip\Services\VipService::privilegeColor($user).PHP_EOL;
} else { echo "  belum ada user VIP aktif di ".$tbl.PHP_EOL; }
P
php /tmp/qi.php 2>&1 | cut -c1-140 | head -14'
echo "DIAG_SELESAI"

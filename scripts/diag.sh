#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qh.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
echo "HASIL privilese warna nama per level:".PHP_EOL;
foreach (DB::table("f_vip__levels")->orderBy("level")->get(["level","is_open"]) as $l) {
  $on = DB::table("f_vip__privileges")->where("level",$l->level)->where("kind","name_color")->value("mode") ?? "-";
  echo "  VIP ".$l->level." buka=".(int)$l->is_open." privilese=".$on.PHP_EOL;
}
$u = DB::table("f_vip__users")->where("expires_at",">",now())->orderByDesc("level")->first();
if ($u) {
  $user = App\Models\User::find($u->user_id);
  echo "  uji user ".$u->user_id." VIP ".$u->level." -> warna: ".Modules\Vip\Services\VipService::privilegeColor($user).PHP_EOL;
} else { echo "  belum ada user VIP aktif".PHP_EOL; }
P
php /tmp/qh.php 2>&1 | cut -c1-140 | head -14'
echo "DIAG_SELESAI"

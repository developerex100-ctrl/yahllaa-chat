#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qf.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
// satu warna nama per level: gradasi 2-4 warna yang berbeda tiap VIP
$warna = [
  1 => "#ff3b30,#ff9500",
  2 => "#ffd60a,#34c759",
  3 => "#00c853,#00b0ff",
  4 => "#2979ff,#7c4dff",
  5 => "#ff2d95,#ff5c8a",
  6 => "#7c4dff,#00e5ff",
  7 => "#ffd700,#ff1744,#00e5ff",
];
foreach ($warna as $level => $hex) {
  $row = DB::table("vip_wares")->where("level", $level)->where("item", "chat_color")->first();
  $data = ["type" => 18, "section" => "identity", "value" => $hex, "updated_at" => now()];
  if ($row) {
    DB::table("vip_wares")->where("id", $row->id)->update($data);
  } else {
    DB::table("vip_wares")->insert($data + ["level" => $level, "item" => "chat_color", "title" => "Chat Color", "sort" => 0, "created_at" => now()]);
  }
  DB::table("vip_levels")->where("level", $level)->update(["color" => explode(",", $hex)[0]]);
}
echo "HASIL warna nama per level:".PHP_EOL;
foreach (DB::table("vip_wares")->where("item","chat_color")->orderBy("level")->get(["level","value"]) as $r) {
  echo "  VIP ".$r->level." -> ".$r->value.PHP_EOL;
}
P
php /tmp/qf.php 2>&1 | cut -c1-120 | head -12'
echo "DIAG_SELESAI"

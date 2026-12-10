#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/w2.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$names = [4=>"Avatar frame",5=>"Chat bubble",6=>"Entrance",10=>"VIP icon",14=>"VIP gifts",22=>"GIF image",28=>"Profile frame"];
foreach ($names as $t=>$label) {
  $q = DB::table("wares")->where("type",$t)->where("enable",1);
  echo str_pad($label,15).": ".$q->count()." ware aktif".PHP_EOL;
}
echo "--- contoh entrance ---".PHP_EOL;
foreach (DB::table("wares")->where("type",6)->where("enable",1)->orderByDesc("id")->limit(5)->get(["id","name","title","img1"]) as $w) {
  echo "#".$w->id." ".($w->name ?: $w->title)." | img1=".($w->img1 ?: "-").PHP_EOL;
}
P
php /tmp/w2.php 2>&1 | tail -15'
echo "DIAG_SELESAI"

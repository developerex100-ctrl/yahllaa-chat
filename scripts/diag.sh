#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" php artisan octane:reload >/dev/null 2>&1
sleep 4
docker exec "$C" sh -c 'cat > /tmp/wr.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use App\Support\FeatureCalls as F;
$u = App\Models\User::find(1);
echo "color (bukan VIP/VIP): [".var_export(F::call("vip.privilege_color","",$u,18),true)."]".PHP_EOL;
echo "getColorName: [".Modules\Mall\Support\UserPackHelper::getColorName($u)."]".PHP_EOL;
echo "has(18): ".var_export(F::call("vip.privilege_has",false,$u,18),true).PHP_EOL;
echo "card: ".json_encode(F::call("vip.card",new stdClass(),"card",$u->id)).PHP_EOL;
echo "ware: ".json_encode(F::call("vip.card","","ware",$u->id,["type"=>18,"item"=>"color"])).PHP_EOL;
$t = $u->createToken("diag")->plainTextToken;
$k = $app->make(Illuminate\Contracts\Http\Kernel::class);
foreach (["/api/rooms?page=1&filter=all","/api/v1/vip","/api/v2/badges"] as $path) {
  $r = Illuminate\Http\Request::create($path,"GET");
  $r->headers->set("Authorization","Bearer ".$t); $r->headers->set("Accept","application/json");
  $res = $k->handle($r);
  echo $path." -> ".$res->getStatusCode()." ".substr($res->getContent(),0,90).PHP_EOL;
}
P
php /tmp/wr.php 2>&1 | tail -12'
echo "=== error baru di log ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%Y-%m-%d).log; grep -h "production.ERROR" "$f" | tail -2 | cut -c1-170'
echo "DIAG_SELESAI"

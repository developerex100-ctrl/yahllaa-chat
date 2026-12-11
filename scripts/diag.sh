#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wc.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$tok = $u->createToken("diag")->plainTextToken;
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/api/rooms?page=1&filter=all", "GET", [], [], [], [
  "HTTP_ACCEPT" => "application/json",
  "HTTP_AUTHORIZATION" => "Bearer ".$tok,
]);
try {
  $res = $kernel->handle($req);
  echo "GET /api/rooms -> HTTP ".$res->getStatusCode()." | ".substr((string) $res->getContent(), 0, 300).PHP_EOL;
} catch (Throwable $e) { echo "GAGAL: ".substr($e->getMessage(), 0, 200).PHP_EOL; }
$cols = Schema::getColumnListing("rooms");
echo "kolom rooms: ".implode(",", array_slice($cols, 0, 18)).PHP_EOL;
foreach (DB::table("rooms")->orderByDesc("id")->limit(9)->get(["id","name","status","enable","type","country_id"]) as $r) {
  echo "  #".$r->id." ".substr((string) $r->name,0,18)." status=".var_export($r->status,true)." enable=".var_export($r->enable,true)." type=".var_export($r->type,true)." negara=".var_export($r->country_id,true).PHP_EOL;
}
P
php /tmp/wc.php 2>&1 | tail -14'
echo "DIAG_SELESAI"

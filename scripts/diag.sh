#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wh.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$tok = $u->createToken("diag")->plainTextToken;
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/api/rooms?page=1&filter=all", "GET", [], [], [], ["HTTP_ACCEPT" => "application/json", "HTTP_AUTHORIZATION" => "Bearer ".$tok]);
$res = $kernel->handle($req);
$json = json_decode((string) $res->getContent(), true);
$n = is_array($json["data"] ?? null) ? count($json["data"]) : 0;
echo "GET /api/rooms -> HTTP ".$res->getStatusCode()." | room terkirim: ".$n.PHP_EOL;
foreach (DB::table("app_features")->whereIn("slug", ["lencana","vipcenter"])->get() as $r) {
  echo "saklar ".$r->slug." = status ".$r->status." | nama ".$r->name.PHP_EOL;
}
P
php /tmp/wh.php 2>&1 | tail -5'
echo "DIAG_SELESAI"

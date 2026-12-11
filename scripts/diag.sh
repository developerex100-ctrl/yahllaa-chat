#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wk.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = DB::table("badge_users")->orderByDesc("id")->first();
$user = App\Models\User::find($u->user_id);
$tok = $user->createToken("diag")->plainTextToken;
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/api/v2/badges", "GET", [], [], [], ["HTTP_ACCEPT" => "application/json", "HTTP_AUTHORIZATION" => "Bearer ".$tok]);
$res = $kernel->handle($req);
$j = json_decode((string) $res->getContent(), true);
echo "api badges -> HTTP ".$res->getStatusCode()." | image=".var_export($j["data"]["all"][0]["image"] ?? null, true).PHP_EOL;
echo "kolom vip_levels: ".implode(",", Schema::getColumnListing("vip_levels")).PHP_EOL;
echo "jumlah level VIP: ".DB::table("vip_levels")->count().PHP_EOL;
P
php /tmp/wk.php 2>&1 | tail -4'
echo "DIAG_SELESAI"

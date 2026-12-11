#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wj.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
echo "== tabel badges ==".PHP_EOL;
foreach (DB::table("badges")->get() as $b) {
  echo "  #".$b->id." ".$b->name." | image=".var_export($b->image ?? null, true)." | sell=".var_export($b->sell ?? null, true).PHP_EOL;
}
echo "== badge yang dipegang user ==".PHP_EOL;
foreach (DB::table("badge_users")->limit(5)->get() as $r) {
  echo "  user ".($r->user_id ?? "?")." badge ".($r->badge_id ?? "?")." tampil=".var_export($r->show ?? ($r->is_show ?? null), true).PHP_EOL;
}
$u = DB::table("badge_users")->orderByDesc("id")->first();
if ($u) {
  $user = App\Models\User::find($u->user_id);
  $tok = $user->createToken("diag")->plainTextToken;
  $kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
  foreach (["/api/v2/badges", "/api/v2/badges/mine"] as $path) {
    $req = Illuminate\Http\Request::create($path, "GET", [], [], [], ["HTTP_ACCEPT" => "application/json", "HTTP_AUTHORIZATION" => "Bearer ".$tok]);
    $res = $kernel->handle($req);
    echo $path." -> HTTP ".$res->getStatusCode()." | ".substr((string) $res->getContent(), 0, 420).PHP_EOL;
  }
}
P
php /tmp/wj.php 2>&1 | tail -14'
echo "DIAG_SELESAI"

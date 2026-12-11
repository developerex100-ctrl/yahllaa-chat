#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pw.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$off = App\Admin\Support\BasePermissions::offered(DB::table("admin_permissions")->get());
$have = DB::table("permission_types")->where("type","admin")->pluck("permission_id")->flip();
$n = 0;
foreach ($off as $p) { if (! isset($have[$p->id])) { DB::table("permission_types")->updateOrInsert(["permission_id"=>$p->id,"type"=>"admin"],["created_at"=>now(),"updated_at"=>now()]); $n++; } }
echo "HASIL pivot admin ditambah: ".$n.PHP_EOL;
$q = App\Models\Permission::whereHas("permissionTypes", fn($x) => $x->where("type","admin"))->orWhere("category","general")->get();
$form = App\Admin\Support\BasePermissions::offered($q);
echo "HASIL form role: ".$form->count()." izin".PHP_EOL;
$vip = $form->where("category","Vip");
echo "  tab Vip: ".$vip->count()." izin".PHP_EOL;
foreach (App\Support\PermissionGroups::byCategory($vip) as $c => $g) { echo "    grup [".$c."]: ".implode(", ", $g->keys()->all()).PHP_EOL; }
$sel = $form->filter(fn($p) => str_starts_with($p->slug, "seller."));
echo "  seller: ".$sel->count().PHP_EOL;
P
php /tmp/pw.php 2>&1 | cut -c1-165 | head -14'
echo "DIAG_SELESAI"

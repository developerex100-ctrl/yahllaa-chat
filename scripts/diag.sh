#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/pu.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use Illuminate\Support\Facades\DB;
$all = DB::table("admin_permissions")->get();
$owners = App\Admin\Support\BasePermissions::owners();
$base = Database\Seeders\PermissionTypeSeeder::baseSlugs();
$noOwner = 0; $ownedDisabled = []; $ownedOk = 0; $baseOnly = 0;
foreach ($all as $p) {
  $own = $owners[$p->slug] ?? null;
  if ($own === null) { if (isset($base[$p->slug])) $baseOnly++; else $noOwner++; continue; }
  $ok = false;
  foreach ($own as $m) { if (Nwidart\Modules\Facades\Module::isEnabled($m)) { $ok = true; break; } }
  if ($ok) $ownedOk++; else $ownedDisabled[implode(",", $own)] = ($ownedDisabled[implode(",", $own)] ?? 0) + 1;
}
echo "HASIL total ".count($all)." | base ".$baseOnly." | milik-modul-aktif ".$ownedOk." | milik-modul-mati ".array_sum($ownedDisabled)." | tanpa-pemilik ".$noOwner.PHP_EOL;
arsort($ownedDisabled);
foreach (array_slice($ownedDisabled, 0, 8, true) as $m => $n) { echo "  mati [".$m."]: ".$n.PHP_EOL; }
P
php /tmp/pu.php 2>&1 | cut -c1-160 | head -12'
echo "DIAG_SELESAI"

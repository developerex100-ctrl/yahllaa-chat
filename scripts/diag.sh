#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wf.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
echo "statuses-file: ".config("modules.activators.file.statuses-file").PHP_EOL;
foreach (["/app/storage/app/modules_statuses.json", "/app/modules_statuses.json"] as $f) {
  $d = file_exists($f) ? json_decode((string) file_get_contents($f), true) : null;
  echo basename(dirname($f))."/".basename($f).": ".(is_array($d) ? "VoiceRooms=".var_export($d["VoiceRooms"] ?? "tidak ada", true)." (".count($d)." kunci)" : "tidak ada").PHP_EOL;
}
echo "class provider ada: ".var_export(class_exists("Modules\\VoiceRooms\\Providers\\VoiceRoomsServiceProvider"), true).PHP_EOL;
try { $m = app("modules"); $en = $m->allEnabled(); echo "modul aktif: ".count($en)." -> ".implode(",", array_map(fn ($x) => $x->getName(), $en)).PHP_EOL; }
catch (Throwable $e) { echo "loader gagal: ".substr($e->getMessage(), 0, 160).PHP_EOL; }
P
php /tmp/wf.php 2>&1 | tail -6'
echo "DIAG_SELESAI"

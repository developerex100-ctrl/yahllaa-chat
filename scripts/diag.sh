#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qt.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use App\Services\Media\MediaTypeDetector;
use App\Services\Media\MediaTypeResolver;
use App\Admin\Support\MediaTypeForm;
// satu berkas contoh untuk tiap jenis, dibuat di dalam container
$png = "/tmp/uji.png"; $jpg = "/tmp/uji.jpg"; $gif = "/tmp/uji.gif"; $webp = "/tmp/uji.webp";
$im = imagecreatetruecolor(8,8); imagepng($im,$png); imagejpeg($im,$jpg); imagegif($im,$gif);
$found = trim((string) shell_exec("find /app/storage -name \"*.webp\" 2>/dev/null | head -1"));
if ($found !== "") copy($found, $webp);
echo "HASIL uji tipe file:".PHP_EOL;
foreach (["png"=>$png,"jpg"=>$jpg,"gif"=>$gif,"webp"=>$webp] as $name=>$path) {
  if (!is_file($path)) { echo "  $name: berkas contoh tidak ada".PHP_EOL; continue; }
  $up = new Illuminate\Http\UploadedFile($path, "uji.".$name, null, null, true);
  $det = MediaTypeDetector::detect($up);
  try { MediaTypeForm::refuseContradiction("img2", $up, "svga"); $tolak = "tidak ditolak"; }
  catch (Throwable $e) { $tolak = "DITOLAK: ".substr($e->getMessage(),0,60); }
  $res = MediaTypeResolver::resolve(detected: $det, posted: $det, previous: null, context: MediaTypeResolver::CONTEXT_GENERIC, manualOverride: false);
  echo "  $name: terbaca=".var_export($det,true)." tersimpan=".var_export($res,true)." -> $tolak".PHP_EOL;
}
P
php /tmp/qt.php 2>&1 | cut -c1-170 | head -8'
echo "DIAG_SELESAI"

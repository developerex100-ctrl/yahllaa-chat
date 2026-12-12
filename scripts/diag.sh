#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qu.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use App\Services\Media\MediaTypeDetector;
use App\Services\Media\MediaTypeResolver;
use App\Admin\Support\MediaTypeForm;
$im = imagecreatetruecolor(8,8);
imagepng($im,"/tmp/u.png"); imagejpeg($im,"/tmp/u.jpg"); imagegif($im,"/tmp/u.gif");
$f = trim((string) shell_exec("find /app/storage -name \"*.webp\" 2>/dev/null | head -1"));
if ($f !== "") copy($f,"/tmp/u.webp");
echo "HASIL uji unggah gambar di form store:".PHP_EOL;
foreach (["png"=>"/tmp/u.png","jpg"=>"/tmp/u.jpg","gif"=>"/tmp/u.gif","webp"=>"/tmp/u.webp"] as $n=>$p) {
  if (!is_file($p)) { echo "  $n: contoh tidak ada".PHP_EOL; continue; }
  $up = new Illuminate\Http\UploadedFile($p, "uji.$n", null, null, true);
  $det = MediaTypeDetector::detect($up);
  try { MediaTypeForm::refuseContradiction("img2", $up, "svga"); $tolak="diterima"; }
  catch (Throwable $e) { $tolak="DITOLAK"; }
  $res = MediaTypeResolver::resolve(detected: $det, posted: $det, previous: null, context: MediaTypeResolver::CONTEXT_GENERIC, manualOverride: false);
  echo "  $n: terbaca=".var_export($det,true)." disimpan=".var_export($res,true)." -> $tolak".PHP_EOL;
}
P
php /tmp/qu.php 2>&1 | cut -c1-160 | head -8'
echo "DIAG_SELESAI"

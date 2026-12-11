#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/qk.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
use App\Support\FeatureCalls;
$u = App\Models\User::find(1);
try { $r = FeatureCalls::call("vip.privilege_has", false, $u); echo "HASIL privilege_has (1 arg): OK ".json_encode($r).PHP_EOL; } catch (Throwable $e) { echo "HASIL privilege_has GAGAL: ".substr($e->getMessage(),0,120).PHP_EOL; }
try { $r = FeatureCalls::call("vip.valid_ids", [], [1]); echo "HASIL valid_ids: ".json_encode($r).PHP_EOL; } catch (Throwable $e) { echo "HASIL valid_ids GAGAL: ".substr($e->getMessage(),0,120).PHP_EOL; }
try { $r = Modules\Mall\Services\Wear\PackEligibility::validVips(1); echo "HASIL validVips(1): OK ".json_encode($r).PHP_EOL; } catch (Throwable $e) { echo "HASIL validVips GAGAL: ".substr($e->getMessage(),0,120).PHP_EOL; }
P
php /tmp/qk.php 2>&1 | cut -c1-200 | head -6'
echo "DIAG_SELESAI"

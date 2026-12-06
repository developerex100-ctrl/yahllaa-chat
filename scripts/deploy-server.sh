#!/usr/bin/env bash
# Menyalin berkas server yang berubah ke container aplikasi di VPS.
# Dijalankan dari GitHub Actions setelah berkasnya di-scp ke /tmp.
set -u

C="${CONTAINER:-appgo-appgo-app-1}"

fail() { echo "GAGAL: $1"; exit "$2"; }

docker inspect "$C" >/dev/null 2>&1 || fail "container $C tidak ada" 10

docker cp /tmp/LuckyGift.php "$C:/app/app/Lucky/LuckyGift.php" || fail "salin LuckyGift.php" 11
docker cp /tmp/LuckyGiftAdminController.php "$C:/app/app/Http/Controllers/LuckyGiftAdminController.php" || fail "salin controller" 12
docker cp /tmp/lucky-index.blade.php "$C:/app/resources/views/lucky/index.blade.php" || fail "salin view panel" 13

docker exec "$C" php -l app/Lucky/LuckyGift.php || fail "sintaks LuckyGift.php" 21
docker exec "$C" php -l app/Http/Controllers/LuckyGiftAdminController.php || fail "sintaks controller" 22

docker exec "$C" php artisan view:clear || echo "view:clear dilewati"

if [ "${RESTART:-true}" = "true" ]; then
  docker restart "$C" >/dev/null || fail "restart" 30
  echo "container di-restart"
fi

echo "DEPLOY_OK"

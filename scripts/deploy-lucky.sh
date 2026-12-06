#!/usr/bin/env bash
# Memasang berkas server Lucky Gift ke container aplikasi.
#
# Jalankan dari dalam salinan repo di VPS:
#   cd /opt/src && git pull && bash scripts/deploy-lucky.sh
#
# Berkasnya diambil dari repo itu sendiri (folder server/), jadi tidak perlu internet.
set -eu

C="${CONTAINER:-appgo-appgo-app-1}"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "Repo : $SRC"
echo "Kontainer: $C"

docker inspect "$C" >/dev/null 2>&1 || { echo "Container $C tidak ditemukan"; exit 10; }

for f in server/app/Lucky/LuckyGift.php \
         server/app/Http/Controllers/LuckyGiftAdminController.php \
         server/resources/views/lucky/index.blade.php; do
  [ -f "$SRC/$f" ] || { echo "Berkas hilang: $SRC/$f"; exit 11; }
done

docker cp "$SRC/server/app/Lucky/LuckyGift.php" "$C:/app/app/Lucky/LuckyGift.php"
docker cp "$SRC/server/app/Http/Controllers/LuckyGiftAdminController.php" "$C:/app/app/Http/Controllers/LuckyGiftAdminController.php"
docker cp "$SRC/server/resources/views/lucky/index.blade.php" "$C:/app/resources/views/lucky/index.blade.php"

docker exec "$C" php -l app/Lucky/LuckyGift.php
docker exec "$C" php -l app/Http/Controllers/LuckyGiftAdminController.php
docker exec "$C" php artisan view:clear || true
docker restart "$C" >/dev/null

echo "SELESAI: berkas Lucky Gift terpasang dan container sudah di-restart."

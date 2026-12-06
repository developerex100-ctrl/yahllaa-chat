#!/usr/bin/env bash
# Memasang berkas server Lucky Gift ke container aplikasi, langsung dari GitHub.
# Pakai di VPS: bash <(curl -fsSL https://raw.githubusercontent.com/developerex100-ctrl/appgo-chat/main/scripts/deploy-lucky.sh)
set -eu

RAW="https://raw.githubusercontent.com/developerex100-ctrl/appgo-chat/main"
C="${CONTAINER:-appgo-appgo-app-1}"

echo "Container: $C"
docker inspect "$C" >/dev/null 2>&1 || { echo "Container $C tidak ditemukan"; exit 10; }

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

curl -fsSL "$RAW/server/app/Lucky/LuckyGift.php" -o "$T/LuckyGift.php"
curl -fsSL "$RAW/server/app/Http/Controllers/LuckyGiftAdminController.php" -o "$T/LuckyGiftAdminController.php"
curl -fsSL "$RAW/server/resources/views/lucky/index.blade.php" -o "$T/lucky-index.blade.php"

docker cp "$T/LuckyGift.php" "$C:/app/app/Lucky/LuckyGift.php"
docker cp "$T/LuckyGiftAdminController.php" "$C:/app/app/Http/Controllers/LuckyGiftAdminController.php"
docker cp "$T/lucky-index.blade.php" "$C:/app/resources/views/lucky/index.blade.php"

docker exec "$C" php -l app/Lucky/LuckyGift.php
docker exec "$C" php -l app/Http/Controllers/LuckyGiftAdminController.php
docker exec "$C" php artisan view:clear || true
docker restart "$C" >/dev/null

echo "SELESAI: berkas Lucky Gift terpasang dan container sudah di-restart."
